import 'dart:async';
import 'dart:convert';
import 'dart:io';

class CoreFailure implements Exception {
  const CoreFailure(this.code);
  final String code;
  @override
  String toString() => code;
}

/// Cancellation acknowledges intent; an already committed save stays successful.
class CoreOperation {
  CoreOperation({
    required this.id,
    required this.result,
    required Future<bool> Function() cancel,
  }) : _cancel = cancel;
  final int id;
  final Future<Object?> result;
  final Future<bool> Function() _cancel;
  Future<bool> cancel() => _cancel();
}

/// Owns one unprivileged process; stdin/stdout are the only control channel.
class CoreClient {
  CoreClient({String? dataDirectory}) : _dataDirectory = dataDirectory;
  // An explicit directory isolates process tests; the app uses the OS user path.
  final String? _dataDirectory;
  /// Android says where it has unpacked the core. The app sets this, so that
  /// this file stays usable without Flutter.
  static Future<Map<String, dynamic>?> Function()? androidCore;
  Process? _process;
  Future<void>? _starting;
  int _nextId = 0;
  bool _closed = false;
  Future<void> _writes = Future<void>.value();
  final Map<int, Completer<Object?>> _pending = {};
  final Map<int, String> _methods = {};
  static bool canCancel(String method) => const {
    'import_subscription',
    'refresh_profile',
    'set_profile_source',
    'test_endpoint',
    'test_profile',
    'choose_place',
    'select_endpoint',
  }.contains(method);

  Future<void> start() {
    if (_closed) return Future<void>.error(const CoreFailure('core_stopped'));
    return _starting ??= _startProcess().whenComplete(() => _starting = null);
  }

  Future<void> _startProcess() async {
    if (_process != null) return;
    const configured = String.fromEnvironment('IRANVPN_CORE');
    final separator = Platform.pathSeparator;
    final executable = configured.isNotEmpty
        ? configured
        : '${File(Platform.resolvedExecutable).parent.path}${separator}IranVPNCore${Platform.isWindows ? '.exe' : ''}';
    try {
      final Process process;
      if (Platform.isAndroid) {
        final how = await androidCore!();
        process = await Process.start(
          how!['executable'] as String,
          (how['arguments'] as List).cast<String>(),
          environment: (how['environment'] as Map).cast<String, String>(),
        );
      } else {
        process = await Process.start(
          executable,
          _dataDirectory == null ? const [] : ['--data-dir', _dataDirectory],
        );
      }
      if (_closed) {
        await process.stdin.close();
        process.kill();
        throw const CoreFailure('core_stopped');
      }
      _process = process;
      process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            try {
              final value = jsonDecode(line) as Map<String, dynamic>;
              final waiter = _pending.remove(value['id']);
              if (waiter == null) return;
              final error = value['error'];
              if (error is Map) {
                waiter.completeError(
                  CoreFailure(error['code'] as String? ?? 'core_error'),
                );
              } else {
                waiter.complete(value['result']);
              }
            } catch (_) {
              _failAll('invalid_core_response');
            }
          }, onError: (Object _) => _failAll('core_stream_failed'));
      // Engine stderr must not reach UI logs without structured redaction.
      process.stderr.listen((_) {});
      unawaited(
        process.exitCode.then((_) {
          if (_process != process) return;
          _process = null;
          _failAll('core_stopped');
        }),
      );
    } on ProcessException {
      throw const CoreFailure('core_missing');
    }
  }

  Future<Object?> request(String method, [Map<String, Object?>? params]) =>
      _send(++_nextId, method, params);

  CoreOperation beginRequest(String method, [Map<String, Object?>? params]) {
    if (!canCancel(method)) throw const CoreFailure('request_not_cancellable');
    final id = ++_nextId;
    var finished = false;
    final result = _send(
      id,
      method,
      params,
    ).whenComplete(() => finished = true);
    return CoreOperation(
      id: id,
      result: result,
      cancel: () => finished ? Future<bool>.value(false) : _cancelRequest(id),
    );
  }

  Future<bool> _cancelRequest(int id) async {
    final result = await request('cancel_request', {'request_id': id});
    return result is Map && result['requested'] == true;
  }

  Future<Object?> _send(
    int id,
    String method,
    Map<String, Object?>? params,
  ) async {
    if (_closed) throw const CoreFailure('core_stopped');
    final process = _process;
    if (process == null) throw const CoreFailure('core_missing');
    final reply = Completer<Object?>();
    _pending[id] = reply;
    _methods[id] = method;
    try {
      // IOSink.flush binds its stream until completion. Serialize writes while
      // allowing replies to remain concurrent and correlated by request ID.
      final write = _writes.then((_) async {
        if (_closed || _process != process) {
          throw const CoreFailure('core_stopped');
        }
        process.stdin.writeln(
          jsonEncode({
            'id': id,
            'method': method,
            if (params != null) 'params': params,
          }),
        );
        await process.stdin.flush();
      });
      _writes = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
      final results =
          await Future.wait<Object?>([
            write,
            reply.future,
          ], eagerError: true).timeout(
            Duration(
              seconds: switch (method) {
                // Every method may be tried, one group after the other.
                'auto_connect' => 900,
                'refresh_free_sources' => 185,
                'connect' => 35,
                'test_profile' || 'choose_place' => 110,
                _ => canCancel(method) ? 35 : 15,
              },
            ),
            onTimeout: () {
              if (canCancel(method)) {
                unawaited(_cancelRequest(id).catchError((Object _) => false));
              }
              throw const CoreFailure('core_timeout');
            },
          );
      return results[1];
    } finally {
      _pending.remove(id);
      _methods.remove(id);
    }
  }

  void _failAll(String code) {
    final waiting = _pending.values.toList();
    _pending.clear();
    _methods.clear();
    for (final waiter in waiting) {
      if (!waiter.isCompleted) waiter.completeError(CoreFailure(code));
    }
  }

  Future<void> close() async {
    if (_closed) return;
    final process = _process;
    if (process != null) {
      final active = _methods.entries
          .where((e) => canCancel(e.value))
          .map((e) => e.key)
          .toList();
      try {
        await Future.wait(active.map(_cancelRequest))
            .timeout(const Duration(seconds: 3));
      } catch (_) {}
      try {
        await request('disconnect');
      } catch (_) {}
      _closed = true;
      await process.stdin.close();
      await process.exitCode.timeout(
        const Duration(seconds: 3),
        onTimeout: () {
          process.kill();
          return -1;
        },
      );
    }
    _closed = true;
    _failAll('core_stopped');
  }
}
