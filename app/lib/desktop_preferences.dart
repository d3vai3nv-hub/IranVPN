part of 'main.dart';

class DesktopPreferences extends StatefulWidget {
  const DesktopPreferences({
    super.key,
    required this.tr,
    required this.heading,
  });
  final String Function(String) tr;
  final Widget heading;
  @override
  State<DesktopPreferences> createState() => _DesktopPreferencesState();
}

class _DesktopPreferencesState extends State<DesktopPreferences> {
  static const channel = MethodChannel('iranvpn/desktop');
  Map<String, dynamic> options = {};
  bool saving = false;
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final result = await channel.invokeMapMethod<String, dynamic>(
        'get_options',
      );
      if (mounted) setState(() => options = result ?? {});
    } on MissingPluginException {
      /* Native options are absent on other platforms and widget fixtures. */
    } on PlatformException {
      /* Leave unavailable options hidden. */
    }
  }

  Future<void> update(String key, bool value) async {
    setState(() => saving = true);
    try {
      await channel.invokeMethod<void>('set_option', {
        'key': key,
        'value': value,
      });
      if (mounted) setState(() => options[key] = value);
    } on PlatformException {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.tr('desktop_setting_failed'))),
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (options['supported'] != true) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.heading,
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: Text(widget.tr('autostart')),
                value: options['autostart'] == true,
                onChanged: saving ? null : (v) => update('autostart', v),
              ),
              SwitchListTile(
                title: Text(widget.tr('minimizeToTray')),
                value: options['minimize_to_tray'] == true,
                onChanged: saving || options['tray_available'] != true
                    ? null
                    : (v) => update('minimize_to_tray', v),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
