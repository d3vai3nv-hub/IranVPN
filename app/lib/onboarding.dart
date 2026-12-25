part of 'main.dart';

/// The first start: a language and one thing to know. The connection mode is
/// on the home page.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({
    super.key,
    required this.settings,
    required this.caps,
    required this.busy,
    required this.onComplete,
    required this.onLanguagePreview,
    this.error,
    this.onRetry,
  });
  final Map<String, dynamic> settings, caps;
  final bool busy;
  final Future<bool> Function(Map<String, Object?>) onComplete;
  final ValueChanged<String> onLanguagePreview;
  final String? error;
  final VoidCallback? onRetry;
  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  late String language = widget.settings['language'] as String? ?? 'fa';
  bool saving = false;
  String tr(String key) => words[key]?[language == 'fa' ? 0 : 1] ?? key;
  bool get interactive => !widget.busy && !saving && widget.error == null;

  Future<void> finish() async {
    final stored = widget.settings['mode'] as String? ?? 'proxy';
    final available =
        widget.caps[switch (stored) {
          'vpn' => 'vpn',
          'system_proxy' => 'system_proxy',
          _ => 'proxy_only',
        }] ==
        true;
    setState(() => saving = true);
    try {
      await widget.onComplete({
        'language': language,
        'region': widget.settings['region'] as String? ?? 'ir',
        'mode': available ? stored : 'proxy',
      });
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget note(String key) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        tr(key),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(color: Neon.quiet),
      ),
    );
    return Directionality(
      textDirection: language == 'fa' ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: Column(
          children: [
            if (widget.error != null)
              MaterialBanner(
                content: Text(widget.error!),
                actions: [
                  TextButton(
                    onPressed: widget.busy ? null : widget.onRetry,
                    child: Text(tr('retry')),
                  ),
                ],
              ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: AppMark(size: 128)),
                        const SizedBox(height: 24),
                        Text(
                          'IranVPN',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 32),
                        NeonSegments<String>(
                          key: const ValueKey('setup-language'),
                          values: const {'fa': 'فارسی', 'en': 'English'},
                          selected: language,
                          enabled: interactive,
                          onSelected: (value) {
                            setState(() => language = value);
                            widget.onLanguagePreview(value);
                          },
                        ),
                        const SizedBox(height: 8),
                        if (widget.caps['vpn'] == true) note('setupPermission'),
                        if (widget.caps['proxy_only'] != true)
                          note('setupEngineMissing'),
                        if (widget.caps['encrypted_profile_storage'] != true)
                          note('setupProtectionMissing'),
                        const SizedBox(height: 32),
                        NeonButton(
                          key: const ValueKey('setup-finish'),
                          onPressed: interactive ? finish : null,
                          label: tr('setupStart'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
