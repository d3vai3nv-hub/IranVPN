part of 'main.dart';

/// What the app asks of Android. On a computer none of it is used.
abstract final class Phone {
  /// Tests set it.
  @visibleForTesting
  static bool? pretend;
  static bool get active => pretend ?? Platform.isAndroid;
  static const channel = MethodChannel('iranvpn/desktop');
  static bool _session = false;

  /// Asks for the permission of the VPN, and keeps the app alive from now on.
  static Future<bool> begin({required bool vpn}) async {
    try {
      final yes = await channel.invokeMethod<bool>('session_begin', {
        'vpn': vpn,
      });
      _session = yes == true;
      return _session;
    } on PlatformException {
      return false;
    }
  }

  /// Without a connection the app may be closed like any other.
  static void end() {
    if (!_session) return;
    _session = false;
    unawaited(
      channel.invokeMethod<void>('session_end').catchError((Object _) {}),
    );
  }
}

/// A text for the phone, where the one for Windows would be wrong.
String wordFor(String key, bool persian) =>
    (Phone.active ? words['phone_$key'] : null)?[persian ? 0 : 1] ??
    words[key]?[persian ? 0 : 1] ??
    key;

/// Which programs of the phone use the VPN.
class AppsPage extends StatefulWidget {
  const AppsPage({super.key, required this.tr, required this.connected});
  final Translate tr;
  final bool connected;
  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> {
  String _mode = 'all', _query = '';
  final _chosen = <String>{};
  List<Map<String, dynamic>>? _apps;
  bool _failed = false, _waiting = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final saved = await Phone.channel.invokeMapMethod<String, dynamic>(
        'get_apps',
      );
      final found = await Phone.channel.invokeListMethod<Object?>('list_apps');
      if (!mounted) return;
      _mode = '${saved?['mode'] ?? 'all'}';
      _waiting = saved?['waiting'] == true;
      _chosen.addAll((saved?['chosen'] as List? ?? []).cast<String>());
      final apps = [
        for (final a in found ?? const <Object?>[])
          Map<String, dynamic>.from(a! as Map),
      ];
      // The chosen ones first, so that they are found again.
      apps.sort((a, b) {
        final first = _chosen.contains(b['id']) ? 1 : 0;
        final second = _chosen.contains(a['id']) ? 1 : 0;
        return first != second
            ? first - second
            : '${a['name']}'.toLowerCase().compareTo(
                '${b['name']}'.toLowerCase(),
              );
      });
      setState(() => _apps = apps);
    } on PlatformException {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _save(VoidCallback change) async {
    setState(change);
    final waiting = await Phone.channel.invokeMethod<bool>('set_apps', {
      'mode': _mode,
      'chosen': _chosen.toList(),
    });
    if (mounted) setState(() => _waiting = waiting == true);
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.tr;
    final quiet = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Neon.quiet);
    final shown = [
      for (final a in _apps ?? const <Map<String, dynamic>>[])
        if ('${a['name']}'.toLowerCase().contains(_query.toLowerCase())) a,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        NeonSegments<String>(
          key: const ValueKey('apps-mode'),
          values: {
            for (final m in const ['all', 'only', 'except']) m: tr('apps_$m'),
          },
          selected: _mode,
          enabled: _apps != null,
          onSelected: (m) => unawaited(_save(() => _mode = m)),
        ),
        const SizedBox(height: 10),
        Text(
          tr(
            _mode != 'all' && _chosen.isEmpty
                ? 'apps_none_hint'
                : 'apps_${_mode}_hint',
          ),
          style: quiet,
        ),
        if (_waiting && widget.connected)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(tr('apps_later'), style: quiet),
          ),
        const SizedBox(height: 12),
        if (_failed)
          Text(tr('error'))
        else if (_apps == null)
          const Center(child: CircularProgressIndicator())
        else if (_mode != 'all') ...[
          TextField(
            decoration: InputDecoration(
              labelText: tr('search'),
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          for (final a in shown)
            CheckboxListTile(
              key: ValueKey('app-${a['id']}'),
              secondary: a['icon'] is Uint8List
                  ? Image.memory(
                      a['icon'] as Uint8List,
                      width: 36,
                      height: 36,
                      gaplessPlayback: true,
                    )
                  : const Icon(Icons.android_rounded, size: 36),
              title: Text(
                '${a['name']}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              value: _chosen.contains(a['id']),
              onChanged: (on) => unawaited(
                _save(
                  () => on == true
                      ? _chosen.add('${a['id']}')
                      : _chosen.remove('${a['id']}'),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
