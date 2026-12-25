part of 'main.dart';

/// Shows the settings of a profile that the user added and changes them. Free
/// configs are not profiles, so nothing here can open one.
class ConfigEditor extends StatefulWidget {
  const ConfigEditor({
    super.key,
    required this.core,
    required this.profile,
    required this.tr,
    required this.editable,
  });
  final CoreClient core;
  final Map<String, dynamic> profile;
  final String Function(String) tr;

  /// False while connected: the settings can be read but not saved.
  final bool editable;
  @override
  State<ConfigEditor> createState() => _ConfigEditorState();
}

class _ConfigEditorState extends State<ConfigEditor> {
  late final _name = TextEditingController(
    text: widget.profile['name'] as String,
  );
  final _source = TextEditingController();
  final _values = <String, TextEditingController>{};
  final _shown = <String>{};
  List<Map<String, dynamic>> _servers = [], _fields = [];
  String _savedSource = '', _protocol = '';
  String? _server, _error;
  bool _edited = false, _busy = true;
  String tr(String key) => widget.tr(key);
  bool get _single => _servers.length == 1 && _savedSource.isEmpty;

  @override
  void initState() {
    super.initState();
    unawaited(_run(_load));
  }

  @override
  void dispose() {
    _name.dispose();
    _source.dispose();
    for (final c in _values.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Runs one request after another. A failure is told inside the dialog and
  /// what was typed stays.
  Future<bool> _run(Future<void> Function() work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
      return true;
    } catch (e) {
      _error = e is CoreFailure ? e.code : 'edit_rejected';
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Map<String, dynamic>> _ask(
    String method, [
    Map<String, Object?> values = const {},
  ]) async => Map<String, dynamic>.from(
    await widget.core.request(method, {
      'profile_id': widget.profile['id'],
      ...values,
    }) as Map,
  );

  Future<void> _load() async {
    final config = await _ask('get_profile_config');
    if (!mounted) return;
    _savedSource = config['source'] as String;
    _source.text = _savedSource;
    _edited = config['edited'] == true;
    _servers = [
      for (final s in config['servers'] as List)
        Map<String, dynamic>.from(s as Map),
    ];
    if (_single) await _open(_servers.single['id'] as String);
  }

  Future<void> _open(String id) async {
    final server = await _ask('get_server_config', {'id': id});
    if (!mounted) return;
    _server = id;
    _protocol = server['protocol'] as String;
    _fields = [
      for (final f in server['fields'] as List)
        Map<String, dynamic>.from(f as Map),
    ];
    _shown.clear();
    for (final c in _values.values) {
      c.dispose();
    }
    _values.clear();
    for (final f in _fields) {
      _values[f['key'] as String] = TextEditingController(
        text: f['value'] as String,
      );
    }
  }

  /// A field that has no meaning with the chosen transport or security stays
  /// away.
  bool _visible(Map<String, dynamic> field) =>
      field['when'] == null ||
      (field['in'] as List).contains(_values[field['when']]?.text);

  Future<void> _rename() async {
    if (_name.text.trim() == widget.profile['name']) return;
    await widget.core.request('rename_profile', {
      'id': widget.profile['id'],
      'name': _name.text,
    });
    widget.profile['name'] = _name.text.trim();
  }

  Future<void> _save() async {
    final close = _server == null || _single;
    final done = await _run(() async {
      final length = _name.text.trim().characters.length;
      if (length < 1 || length > 80) throw const CoreFailure('invalid_name');
      if (_server == null) {
        await _rename();
        if (_source.text.trim() != _savedSource) {
          await _ask('set_profile_source', {
            'url': subscriptionAddress(_source.text),
          });
        }
        return;
      }
      final result = await _ask('edit_server', {
        'id': _server,
        'values': {
          for (final f in _fields)
            if (_visible(f) && _values[f['key']]!.text != f['value'])
              f['key'] as String: _values[f['key']]!.text,
        },
      });
      if (close) {
        // Its ID is made from its settings.
        _server = result['id'] as String;
        await _rename();
      } else {
        _server = null;
        _fields = [];
        await _load();
      }
    });
    if (done && close && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final list = _server == null;
    return AlertDialog(
      key: const ValueKey('config-editor'),
      title: Text(tr(list || _single ? 'configSettings' : 'serverSettings')),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_busy) const LinearProgressIndicator(),
              if (!widget.editable) _note(tr('editConnected')),
              if (list || _single)
                _text('name', _name, label: tr('name'), ltr: false),
              if (list) ..._profileRows() else ..._serverRows(),
              if (_error != null && !_belongsToField(_error!))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    tr(_error!),
                    key: const ValueKey('config-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy
              ? null
              : list || _single
              ? () => Navigator.pop(context)
              : () => setState(() {
                  _server = null;
                  _fields = [];
                  _error = null;
                }),
          child: Text(tr(widget.editable ? 'cancel' : 'close')),
        ),
        if (widget.editable)
          FilledButton(
            key: const ValueKey('save-config'),
            onPressed: _busy || _servers.isEmpty
                ? null
                : () => unawaited(_save()),
            child: Text(tr('save')),
          ),
      ],
    );
  }

  bool _belongsToField(String code) =>
      code.startsWith('edit_') &&
      (_values.containsKey(code.substring(5)) && _server != null ||
          code == 'edit_source');

  String? _fieldError(String key) => _error == 'edit_$key'
      ? words.containsKey(_error)
            ? tr(_error!)
            : tr('editInvalid')
      : null;

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );

  Widget _text(
    String key,
    TextEditingController controller, {
    required String label,
    bool secret = false,
    bool ltr = true,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      key: ValueKey('field-$key'),
      controller: controller,
      readOnly: !widget.editable || _busy,
      obscureText: secret && !_shown.contains(key),
      textDirection: ltr ? TextDirection.ltr : null,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: label,
        errorText: _fieldError(key),
        errorMaxLines: 3,
        suffixIcon: secret
            ? IconButton(
                tooltip: tr('showSecret'),
                icon: Icon(
                  _shown.contains(key)
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () => setState(
                  () => _shown.contains(key)
                      ? _shown.remove(key)
                      : _shown.add(key),
                ),
              )
            : null,
      ),
    ),
  );

  List<Widget> _profileRows() => [
    if (_savedSource.isNotEmpty) ...[
      _text('source', _source, label: tr('sourceAddress')),
      _note(tr(_edited ? 'sourceEdited' : 'sourceHint')),
    ],
    if (_servers.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(tr('chooseServer')),
      ),
    // Only the visible rows are built; a subscription can be long.
    if (_servers.isNotEmpty)
      SizedBox(
        height: math.min(_servers.length * 56.0, 280),
        child: ListView.builder(
          itemExtent: 56,
          itemCount: _servers.length,
          itemBuilder: (_, i) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              EndpointView.title(_servers[i], tr('servers')),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text('${_servers[i]['protocol']}'),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _busy
                ? null
                : () =>
                      unawaited(_run(() => _open(_servers[i]['id'] as String))),
          ),
        ),
      ),
  ];

  List<Widget> _serverRows() => [
    _note('${tr('configKind')} $_protocol'),
    if (_savedSource.isNotEmpty) _note(tr('sourceHint')),
    for (final f in _fields)
      if (_visible(f))
        if (f['options'] case final List options)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: DropdownButtonFormField<String>(
              key: ValueKey('field-${f['key']}'),
              initialValue: _values[f['key']]!.text,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _label(f['key'] as String),
                errorText: _fieldError(f['key'] as String),
              ),
              items: [
                for (final o in options.cast<String>())
                  DropdownMenuItem(
                    value: o,
                    child: Text(o.isEmpty ? tr('notSet') : o),
                  ),
              ],
              onChanged: !widget.editable || _busy
                  ? null
                  : (v) => setState(() => _values[f['key']]!.text = v ?? ''),
            ),
          )
        else
          _text(
            f['key'] as String,
            _values[f['key']]!,
            label: _label(f['key'] as String),
            secret: f['secret'] == true,
          ),
  ];

  /// A parameter without a name of its own keeps the one it has in the link.
  String _label(String key) =>
      words.containsKey('field_$key') ? tr('field_$key') : key;
}
