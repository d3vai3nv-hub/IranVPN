part of 'main.dart';

extension _RouteTransferActions on _DashboardState {
  Future<String?> _loadRulesFile() async {
    final path = await const MethodChannel('iranvpn/desktop')
        .invokeMethod<String>('pick_rules_file');
    if (path == null || path.isEmpty) return null;
    final file = File(path);
    if (await file.length() > 256 * 1024) throw const FormatException();
    final bytes = await file
        .openRead(0, 256 * 1024 + 1)
        .fold<List<int>>(<int>[], (all, part) => all..addAll(part));
    if (bytes.length > 256 * 1024) throw const FormatException();
    return utf8.decode(bytes);
  }

  Future<void> _exportRules() async {
    final result = await _act('export_rules');
    if (result is Map && result['payload'] is String) {
      await Clipboard.setData(ClipboardData(text: result['payload'] as String));
      if (mounted) notify(tr('copied'));
    }
  }

  Future<void> _resetRules() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('resetRules')),
        content: Text(tr('resetRulesConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            key: const ValueKey('confirm-reset-rules'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('resetRules')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _saveRules([]);
  }

  Future<void> _importRules() async {
    final payload = TextEditingController();
    String strategy = 'append';
    bool confirmed = false, saving = false;
    String? error;
    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) {
            final validSize = utf8.encode(payload.text).length <= 256 * 1024;
            final canImport =
                !saving &&
                validSize &&
                payload.text.trim().isNotEmpty &&
                (strategy != 'replace' || confirmed);
            return AlertDialog(
              title: Text(tr('importRules')),
              content: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 560,
                  maxHeight: MediaQuery.sizeOf(ctx).height * .6,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(tr('rulesTransferHint')),
                      const SizedBox(height: 16),
                      TextField(
                        key: const ValueKey('import-rules-payload'),
                        controller: payload,
                        enabled: !saving,
                        minLines: 4,
                        maxLines: 8,
                        maxLength: 256 * 1024,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: tr('rulesJSON'),
                          errorText: validSize ? error : tr('rulesTooLarge'),
                        ),
                        onChanged: (_) => update(() => error = null),
                      ),
                      TextButton.icon(
                        key: const ValueKey('pick-rules-file'),
                        onPressed: saving
                            ? null
                            : () async {
                                try {
                                  final text = await _loadRulesFile();
                                  if (!ctx.mounted || text == null) return;
                                  payload.text = text;
                                  update(() => error = null);
                                } catch (_) {
                                  if (ctx.mounted)
                                    update(() => error = tr('filePath'));
                                }
                              },
                        icon: const Icon(Icons.file_open_outlined),
                        label: Text(tr('file')),
                      ),
                      TextButton.icon(
                        key: const ValueKey('paste-rules'),
                        onPressed: saving
                            ? null
                            : () async {
                                final data = await Clipboard.getData(
                                  'text/plain',
                                );
                                if (!ctx.mounted) return;
                                final text = data?.text ?? '';
                                if (utf8.encode(text).length > 256 * 1024) {
                                  update(() => error = tr('rulesTooLarge'));
                                } else {
                                  payload.text = text;
                                  update(() => error = null);
                                }
                              },
                        icon: const Icon(Icons.content_paste),
                        label: Text(tr('clipboard')),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: const ValueKey('import-rules-strategy'),
                        initialValue: strategy,
                        isExpanded: true,
                        items: [
                          for (final value in ['append', 'replace'])
                            DropdownMenuItem(
                              value: value,
                              child: Text(tr('rules_$value')),
                            ),
                        ],
                        onChanged: saving
                            ? null
                            : (value) => update(() {
                                strategy = value!;
                                confirmed = false;
                              }),
                      ),
                      if (strategy == 'replace')
                        CheckboxListTile(
                          key: const ValueKey('confirm-replace-rules'),
                          contentPadding: EdgeInsets.zero,
                          value: confirmed,
                          title: Text(tr('replaceRulesConfirm')),
                          onChanged: saving
                              ? null
                              : (value) =>
                                    update(() => confirmed = value == true),
                        ),
                      if (saving) const LinearProgressIndicator(),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(ctx),
                  child: Text(tr('cancel')),
                ),
                FilledButton(
                  key: const ValueKey('submit-import-rules'),
                  onPressed: canImport
                      ? () async {
                          update(() => saving = true);
                          final result = await _act('import_rules', {
                            'payload': payload.text,
                            'strategy': strategy,
                            'confirm': confirmed,
                          });
                          if (!ctx.mounted) return;
                          if (result is Map && result['imported'] is int) {
                            Navigator.pop(ctx);
                          } else {
                            update(() {
                              saving = false;
                              error = tr('invalid_rules');
                            });
                          }
                        }
                      : null,
                  child: Text(tr('importRules')),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      unawaited(
        Future<void>.delayed(
          const Duration(milliseconds: 350),
          payload.dispose,
        ),
      );
    }
  }
}
