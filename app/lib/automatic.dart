part of 'main.dart';

typedef Translate = String Function(String key);

String _named(Object? text, bool persian) =>
    text is Map ? '${text[persian ? 'fa' : 'en'] ?? ''}' : '';

/// What the automatic mode is doing, in words a person can act on.
String autoStateText(
  Map<String, dynamic> auto,
  Translate tr, {
  bool ownOnly = false,
}) {
  final state = auto['state'] as String? ?? 'idle';
  final reason = auto['reason'] as String? ?? '';
  return switch (state) {
    'racing' when (auto['total'] as num? ?? 0) > 0 =>
      '${tr('auto_racing')} (${auto['tried'] ?? 0}/${auto['total']})',
    'switching'
        when const {
          'sites_failed',
          'place_failed',
          'place_changing',
        }.contains(reason) =>
      tr(reason),
    'failed' when reason == 'place_failed' => tr(reason),
    'connected' || 'limited' when auto['sites_fail'] == true => tr(
      ownOnly ? 'sitesFailOwn' : 'sitesFail',
    ),
    'limited' when auto['some_sites_only'] == true => tr('auto_some_sites'),
    'failed'
        when auto['background'] is Map &&
            ((auto['background'] as Map)['found'] as num? ?? 0) > 0 =>
      tr('autoFound'),
    'failed' || 'offline' when reason.isNotEmpty => tr(reason),
    _ => tr('auto_$state'),
  };
}

/// The one card under the button: whose config carries the traffic, the network
/// and the exit. It never tells how the connection works.
class AutoCard extends StatelessWidget {
  const AutoCard({
    super.key,
    required this.auto,
    required this.tr,
    this.own = '',
  });
  final Map<String, dynamic> auto;

  /// The name of the user's own profile.
  final String own;
  final Translate tr;
  @override
  Widget build(BuildContext context) {
    final network = auto['network'];
    final operator = network is Map ? '${network['operator'] ?? ''}' : '';
    final facts = [
      auto['own'] == true && own.isNotEmpty ? own : tr('freeConfig'),
      if (operator.isNotEmpty && operator != 'unknown')
        operatorName(operator, tr),
      if ('${auto['exit_country'] ?? ''}'.isNotEmpty)
        '${tr('autoExit')} ${auto['exit_country']}',
      if ((auto['latency_ms'] as num? ?? 0) > 0)
        '${auto['latency_ms']} ${tr('ms')}',
    ];
    return Card(
      child: ListTile(
        key: const ValueKey('auto-card'),
        dense: true,
        leading: Icon(
          auto['state'] == 'limited'
              ? Icons.warning_amber_rounded
              : Icons.bolt_rounded,
          color: auto['state'] == 'limited' ? Neon.amber : Neon.cyan,
        ),
        title: Text(
          auto['state'] == 'limited' ? tr('outcome_limited') : tr('connected'),
        ),
        subtitle: Text(
          [
            // Isolated, so that Latin and Persian parts keep their order.
            facts.map((fact) => '\u2068$fact\u2069').join(' · '),
            if (auto['vpn'] != true && auto['system_proxy'] != true)
              '${tr('autoManualProxy')} 127.0.0.1:${auto['port'] ?? ''}',
          ].where((line) => line.isNotEmpty).join('\n'),
        ),
      ),
    );
  }
}

/// Ping and speed of one profile, or why there are none.
class ProfileSpeed extends StatelessWidget {
  const ProfileSpeed({super.key, required this.result, required this.tr});
  final Object result;
  final Translate tr;
  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    final r = result;
    if (r is! Map)
      return Text(tr('$r'), style: style?.copyWith(color: Neon.amber));
    String rate(String key) =>
        SpeedMeter.text((r[key] as num? ?? 0).toDouble() * 1000 / 8);
    final facts = [
      '${tr('ping')} \u2068${r['latency_ms']} ms\u2069',
      for (final (key, label) in const [
        ('down_kbps', 'download'),
        ('up_kbps', 'upload'),
      ])
        if ((r[key] as num? ?? 0) > 0) '${tr(label)} \u2068${rate(key)}\u2069',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Always one line: a long number gets smaller instead of moving down.
        Row(
          children: [
            for (final (i, fact) in facts.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    fact,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: Neon.cyan),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (r['complete'] != true)
          Text(
            tr('speedIncomplete'),
            style: style?.copyWith(color: Neon.amber),
          ),
      ],
    );
  }
}

String operatorName(String id, Translate tr) {
  final name = tr('operator_$id');
  return name.startsWith('operator_') ? tr('operator_unknown') : name;
}

String eventText(String code, Translate tr) {
  final text = tr('event_$code');
  return text.startsWith('event_') ? code.replaceAll('_', ' ') : text;
}

/// Local time of day of an event.
String clockText(String time) {
  final at = DateTime.tryParse(time)?.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return at == null
      ? ''
      : '${two(at.hour)}:${two(at.minute)}:${two(at.second)}';
}

/// How far the test of every method is, in one line. Empty before the first.
String backgroundText(Map<String, dynamic> auto, Translate tr) {
  final b = auto['background'];
  if (b is! Map) return '';
  final tried = b['tried'] as num? ?? 0,
      total = b['total'] as num? ?? 0,
      found = b['found'] as num? ?? 0;
  return switch (b['state']) {
    'running' when total == 0 => tr('testNames'),
    'running' when tried >= total => tr('testFilter'),
    'running' => '${tr('testRunning')} ($tried/$total)',
    'done' => tr(
      'testDone',
    ).replaceFirst('{n}', '$tried').replaceFirst('{m}', '$found'),
    'stopped' => tr(
      'testStopped',
    ).replaceFirst('{n}', '$tried').replaceFirst('{m}', '$total'),
    _ => '',
  };
}

/// The progress of the background test, on the first page. Opens the log.
class BackgroundLine extends StatelessWidget {
  const BackgroundLine({
    super.key,
    required this.auto,
    required this.tr,
    required this.onTap,
  });
  final Map<String, dynamic> auto;
  final Translate tr;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final text = backgroundText(auto, tr);
    if (text.isEmpty) return const SizedBox.shrink();
    final running = (auto['background'] as Map)['state'] == 'running';
    return TextButton.icon(
      key: const ValueKey('background-line'),
      onPressed: onTap,
      icon: running
          ? const SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.fact_check_outlined, size: 18),
      label: Text(text, textAlign: TextAlign.center),
    );
  }
}

/// The one report: how complete it is, and the button that saves it.
class ReportCard extends StatefulWidget {
  const ReportCard({
    super.key,
    required this.auto,
    required this.core,
    required this.tr,
  });
  final Map<String, dynamic> auto;
  final CoreClient core;
  final Translate tr;
  @override
  State<ReportCard> createState() => _ReportCardState();
}

class _ReportCardState extends State<ReportCard> {
  bool _busy = false;
  String? _note;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    String note;
    try {
      final report = await widget.core.request('save_report') as Map;
      await Clipboard.setData(ClipboardData(text: '${report['text'] ?? ''}'));
      final path = '${report['path'] ?? ''}';
      note = path.isEmpty
          ? widget.tr('reportCopied')
          : '${widget.tr('reportSaved')}\n\u2068$path\u2069';
    } catch (e) {
      note = widget.tr(e is CoreFailure ? e.code : 'error');
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _note = note;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.tr;
    final background = widget.auto['background'];
    final state = background is Map ? background['state'] : null;
    final running = state == 'running';
    final total = background is Map ? background['total'] as num? ?? 0 : 0,
        tried = background is Map ? background['tried'] as num? ?? 0 : 0;
    final progress = backgroundText(widget.auto, tr);
    return Card(
      key: const ValueKey('report-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('reportTitle'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(progress.isEmpty ? tr('reportHint') : progress),
            if (running) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: total == 0 || tried >= total ? null : tried / total,
              ),
            ],
            if (running || state == 'done') ...[
              const SizedBox(height: 8),
              Text(tr(running ? 'reportWait' : 'reportReady')),
            ],
            const SizedBox(height: 12),
            NeonButton(
              key: const ValueKey('save-report'),
              onPressed: _busy ? null : () => unawaited(_save()),
              icon: Icons.save_alt_rounded,
              label: tr('reportSave'),
            ),
            if (_note != null) ...[
              const SizedBox(height: 12),
              SelectableText(_note!),
            ],
          ],
        ),
      ),
    );
  }
}

/// Switches for the public sources of free configs.
class FreeSources extends StatefulWidget {
  const FreeSources({
    super.key,
    required this.core,
    required this.persian,
    required this.tr,
    this.embedded = false,
  });
  final CoreClient core;
  final bool persian;
  final Translate tr;

  /// Part of another scrolling page, where the first download is still running.
  final bool embedded;
  @override
  State<FreeSources> createState() => _FreeSourcesState();
}

class _FreeSourcesState extends State<FreeSources> {
  Map<String, dynamic>? _listing;
  bool _busy = true;
  String? _error;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    unawaited(_run(() => widget.core.request('list_free_sources')));
    if (widget.embedded) {
      _timer = Timer.periodic(const Duration(seconds: 4), (_) async {
        if (_busy) return;
        try {
          final value = await widget.core.request('list_free_sources');
          if (mounted && !_busy && value is Map) {
            setState(() => _listing = Map<String, dynamic>.from(value));
          }
        } catch (_) {
          // The next round or the user's own action shows the problem.
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<Object?> Function() work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final value = await work();
      if (!mounted || value is! Map) return;
      final listing = value['listing'] is Map ? value['listing'] : value;
      setState(() => _listing = Map<String, dynamic>.from(listing as Map));
    } catch (e) {
      if (mounted) {
        setState(() => _error = widget.tr(e is CoreFailure ? e.code : 'error'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enable(Map<dynamic, dynamic> source, bool on) async {
    var accept = false;
    if (on &&
        source['consent_required'] == true &&
        _listing?['consent_accepted'] != true) {
      accept =
          await askFreeConsent(
            context,
            _listing!['consent'],
            widget.persian,
            widget.tr,
          ) ==
          true;
      if (!accept || !mounted) return;
    }
    await _run(
      () => widget.core.request('set_free_source_enabled', {
        'id': source['id'],
        'enabled': on,
        if (accept) 'accept_consent': true,
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sources = _listing?['sources'] as List? ?? const [];
    return ListView(
      key: const ValueKey('free-sources'),
      shrinkWrap: true,
      physics: widget.embedded ? const NeverScrollableScrollPhysics() : null,
      padding: widget.embedded
          ? const EdgeInsets.only(top: 16)
          : const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        Text(
          widget.tr('freeSources'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null) Text(_error!),
        // Numbered, because their names would tell how the connection works.
        for (final (i, source)
            in sources.whereType<Map<dynamic, dynamic>>().indexed)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${widget.tr('freeSource')} ${i + 1}'),
            subtitle: Text(
              '${source['endpoint_count'] ?? 0} ${widget.tr('servers')}'
              '${source['some_sites_only'] == true ? ' · ${widget.tr('someSitesOnly')}' : ''}',
            ),
            value: source['enabled'] == true,
            onChanged: _busy ? null : (on) => unawaited(_enable(source, on)),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const ValueKey('refresh-free-sources'),
          onPressed: _busy
              ? null
              : () => unawaited(
                  _run(() => widget.core.request('refresh_free_sources')),
                ),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(widget.tr('refresh')),
        ),
      ],
    );
  }
}

/// Asks once before the free networks are contacted. True means accepted.
Future<bool?> askFreeConsent(
  BuildContext context,
  Object? consent,
  bool persian,
  Translate tr,
) => showDialog<bool>(
  context: context,
  builder: (ctx) => AlertDialog(
    key: const ValueKey('free-consent'),
    title: Text(tr('freeConsentTitle')),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_named(consent is Map ? consent['text'] : null, persian)),
            const SizedBox(height: 12),
            if (consent is Map && consent['links'] is List)
              for (final link in consent['links'] as List)
                SelectableText('$link', textDirection: TextDirection.ltr),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx, false),
        child: Text(tr('freeConsentNo')),
      ),
      FilledButton(
        key: const ValueKey('accept-free-consent'),
        onPressed: () => Navigator.pop(ctx, true),
        child: Text(tr('freeConsentYes')),
      ),
    ],
  ),
);
