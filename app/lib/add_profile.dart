part of 'main.dart';

/// What the core has to do to add a profile.
typedef ProfileRequest = ({String method, Map<String, Object?> values});

/// One field for the name and one for the config, whatever its type is.
class AddProfileDialog extends StatefulWidget {
  const AddProfileDialog({
    super.key,
    required this.tr,
    required this.notify,
    required this.askPath,
  });
  final String Function(String) tr;
  final void Function(String) notify;
  final Future<String?> Function() askPath;
  @override
  State<AddProfileDialog> createState() => _AddProfileDialogState();
}

class _AddProfileDialogState extends State<AddProfileDialog> {
  final _name = TextEditingController(), _body = TextEditingController();
  // Missing values are only named after the first try.
  bool _checked = false;
  String tr(String key) => widget.tr(key);

  @override
  void dispose() {
    _name.dispose();
    _body.dispose();
    super.dispose();
  }

  void _submit() {
    final subscription =
        guessConfig(_body.text).kind == ConfigKind.subscription;
    Navigator.pop<ProfileRequest>(context, (
      method: subscription ? 'import_subscription' : 'import_profile',
      values: {
        'name': _name.text,
        if (subscription)
          'url': subscriptionAddress(_body.text)
        else
          'payload': _body.text,
      },
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('add')),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              maxLength: 80,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr('name'),
                errorText: _checked && _name.text.trim().isEmpty
                    ? tr('nameNeeded')
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('profile-payload'),
              controller: _body,
              minLines: 1,
              maxLines: 4,
              keyboardType: TextInputType.multiline,
              textDirection: TextDirection.ltr,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(labelText: tr('configAddress')),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: ValueListenableBuilder(
                valueListenable: _body,
                builder: (ctx, value, _) =>
                    _configNote(ctx, guessConfig(value.text)),
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.content_paste),
                  label: Text(tr('clipboard')),
                  onPressed: () async {
                    final data = await Clipboard.getData(Clipboard.kTextPlain);
                    if (mounted) _body.text = data?.text ?? '';
                  },
                ),
                TextButton.icon(
                  icon: const Icon(Icons.file_open_outlined),
                  label: Text(tr('file')),
                  onPressed: () async {
                    String? path;
                    try {
                      path = await const MethodChannel('iranvpn/desktop')
                          .invokeMethod<String>('pick_profile_file');
                    } on MissingPluginException {
                      path = await widget.askPath();
                    } on PlatformException {
                      widget.notify(tr('filePath'));
                      return;
                    }
                    if (path == null || path.trim().isEmpty) return;
                    try {
                      final f = File(path.trim());
                      if (await f.length() > 2 * 1024 * 1024)
                        throw const FormatException();
                      final data = await f
                          .openRead(0, 2 * 1024 * 1024 + 1)
                          .fold<List<int>>(
                            <int>[],
                            (all, part) => all..addAll(part),
                          );
                      if (data.length > 2 * 1024 * 1024)
                        throw const FormatException();
                      final text = utf8.decode(data);
                      if (mounted) _body.text = text;
                    } catch (_) {
                      widget.notify(tr('filePath'));
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(tr('cancel')),
      ),
      FilledButton(
        onPressed: () =>
            _name.text.trim().isEmpty || !guessConfig(_body.text).usable
            ? setState(() => _checked = true)
            : _submit(),
        child: Text(tr('add')),
      ),
    ],
  );

  /// Says what the config field holds, or why it cannot be used.
  Widget _configNote(BuildContext ctx, ConfigGuess guess) {
    final theme = Theme.of(ctx);
    if (guess.kind == ConfigKind.empty && !_checked) {
      return const SizedBox.shrink();
    }
    final text = switch (guess.kind) {
      ConfigKind.empty => tr('configNeeded'),
      ConfigKind.link =>
        '${guess.protocols.join(', ')}'
            '${guess.count > 1 ? ' (${guess.count})' : ''}',
      ConfigKind.subscription => tr('subscription'),
      ConfigKind.json => 'JSON',
      ConfigKind.clash => 'Clash YAML',
      ConfigKind.insecure => tr('configInsecure'),
      ConfigKind.mixed => tr('configMixed'),
      ConfigKind.unsupported =>
        guess.scheme.isEmpty
            ? tr('configUnknown')
            : tr('configScheme').replaceFirst('{}', guess.scheme),
    };
    final color = guess.usable
        ? theme.colorScheme.secondary
        : theme.colorScheme.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              guess.usable
                  ? Icons.check_circle_outline
                  : Icons.error_outline_rounded,
              size: 18,
              color: color,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                guess.usable ? '${tr('configKind')} $text' : text,
                key: const ValueKey('config-note'),
                style: theme.textTheme.bodySmall?.copyWith(color: color),
              ),
            ),
          ],
        ),
        if (guess.kind == ConfigKind.json || guess.kind == ConfigKind.clash)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(tr('importScope'), style: theme.textTheme.bodySmall),
          ),
      ],
    );
  }
}
