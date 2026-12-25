import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

// Material entry point for the pinned Flutter 3.50 SDK.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'config_kind.dart';
import 'endpoint_view.dart';
import 'core_client.dart';
import 'strings.dart';
part 'add_profile.dart';
part 'automatic.dart';
part 'config_editor.dart';
part 'onboarding.dart';
part 'phone.dart';
part 'places.dart';
part 'route_transfer.dart';
part 'visuals.dart';
part 'desktop_preferences.dart';

const appVersion = String.fromEnvironment(
  'IRANVPN_VERSION',
  defaultValue: 'development',
);

void main() {
  CoreClient.androidCore = () => const MethodChannel(
    'iranvpn/desktop',
  ).invokeMapMethod<String, dynamic>('core');
  runApp(const IranVpnApp());
}

class IranVpnApp extends StatefulWidget {
  const IranVpnApp({super.key, this.client});
  final CoreClient? client;
  @override
  State<IranVpnApp> createState() => _IranVpnAppState();
}

class _IranVpnAppState extends State<IranVpnApp> {
  String language = 'fa';
  String? _desktopLanguage;
  Future<void> _syncDesktopLanguage(String value) async {
    try {
      await const MethodChannel('iranvpn/desktop')
          .invokeMethod<void>('set_locale', value);
    } on MissingPluginException {
    } on PlatformException {}
  }

  void preferences(Map<String, dynamic> s) {
    final l = s['language'] as String? ?? 'fa';
    if (l != language) setState(() => language = l);
    if (l != _desktopLanguage) {
      _desktopLanguage = l;
      unawaited(_syncDesktopLanguage(l));
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'IranVPN',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    builder: (context, child) => Directionality(
      textDirection: language == 'fa' ? TextDirection.rtl : TextDirection.ltr,
      child: NeonBackdrop(child: child!),
    ),
    home: Dashboard(
      language: language,
      onPreferences: preferences,
      client: widget.client,
    ),
  );
}

class Dashboard extends StatefulWidget {
  const Dashboard({
    super.key,
    required this.language,
    required this.onPreferences,
    this.client,
  });
  final CoreClient? client;
  final String language;
  final void Function(Map<String, dynamic>) onPreferences;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final CoreClient _core;
  Map<String, dynamic> _status = {},
      _settings = {},
      _caps = {},
      _engine = {},
      _systemProxy = {},
      _auto = {};
  bool _consentAsked = false;
  // Results of the speed test by profile: a map, or the code of a failure.
  final _speeds = <String, Object>{};
  String? _testedProfile;
  List<dynamic> _profiles = [], _endpoints = [], _rules = [], _logs = [];
  Timer? _timer;
  late final AnimationController _pulse;
  int _unseen = 0;
  bool _busy = true, _polling = false;
  bool _uiActive = true;
  int _page = 0, _loadGeneration = 0;
  String? _problem;
  String _query = '', _proxyQuery = '';
  final _meter = SpeedMeter();
  final _clock = Stopwatch()..start();
  String? _operation;
  CoreOperation? _pendingOperation;
  bool _cancellingOperation = false;
  String get operationLabel => tr(switch (_operation) {
    'import_subscription' => 'fetchingSubscription',
    'refresh_profile' => 'refreshingProfile',
    'test_endpoint' => 'testingProxy',
    'test_profile' => 'testingProfile',
    'select_endpoint' => 'switchingProxy',
    'choose_place' when connected => 'place_changing',
    _ => 'working',
  });
  String tr(String k) => wordFor(k, widget.language == 'fa');
  bool get connected => _status['state'] == 'connected';
  bool get automatic => _caps['automatic'] == true;

  /// Only the ticked profile is used, without the free configs.
  bool get ownOnly =>
      automatic && selected != null && _settings['own_only'] == true;
  bool get connecting =>
      _operation == 'connect' || _operation == 'auto_connect';
  bool get proxyRecovery => _systemProxy['recovery_required'] == true;
  bool modeEnabled(String mode) => switch (mode) {
    'proxy' => _caps['proxy_only'] == true,
    'system_proxy' => _caps['system_proxy'] == true,
    'vpn' => _caps['vpn'] == true,
    _ => false,
  };
  bool get editable => !_busy && !connected && _problem == null;
  Map<String, dynamic>? get selected {
    for (final p in _profiles) {
      if (p['id'] == _status['active_profile'])
        return Map<String, dynamic>.from(p as Map);
    }
    return null;
  }

  String message(Object e) => e is CoreFailure ? tr(e.code) : tr('error');
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _uiActive = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _core = widget.client ?? CoreClient();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (Phone.active) {
      Phone.channel.setMethodCallHandler((call) async {
        // The button of the notification.
        if (call.method == 'disconnect' &&
            mounted &&
            (connected || connecting)) {
          await _toggle();
        }
      });
    }
    unawaited(_start());
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      // Nobody sees the page of a phone in a pocket.
      if (Phone.active && !_uiActive && ++_unseen % 15 != 0) return;
      if (!_polling && _problem == null) unawaited(_poll());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    setState(() => _uiActive = state == AppLifecycleState.resumed);
    if (_uiActive && !_polling && _problem == null) unawaited(_poll());
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      await _core.start();
      await _reload();
    } catch (e) {
      if (mounted) setState(() => _problem = message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reload() async {
    final generation = ++_loadGeneration;
    final r = await Future.wait([
      _core.request('get_status'),
      _core.request('get_settings'),
      _core.request('get_capabilities'),
      _core.request('list_profiles'),
      _core.request('get_rules'),
      _core.request('get_logs'),
      _core.request('get_engine_status'),
      _core.request('get_system_proxy_status'),
    ]);
    if (!mounted || generation != _loadGeneration) return;
    final settings = Map<String, dynamic>.from(r[1] as Map),
        status = Map<String, dynamic>.from(r[0] as Map);
    List<dynamic> endpoints = [];
    final id = status['active_profile'];
    if (id is String && id.isNotEmpty) {
      endpoints = await _core.request('list_endpoints', {'id': id}) as List;
    }
    final automatic = (r[2] as Map)['automatic'] == true
        ? Map<String, dynamic>.from(await _core.request('auto_status') as Map)
        : <String, dynamic>{};
    if (!mounted || generation != _loadGeneration) return;
    setState(() {
      _auto = automatic;
      _status = status;
      _settings = settings;
      _caps = Map<String, dynamic>.from(r[2] as Map);
      _profiles = r[3] as List;
      _rules = r[4] as List;
      _logs = r[5] as List;
      _engine = Map<String, dynamic>.from(r[6] as Map);
      _systemProxy = Map<String, dynamic>.from(r[7] as Map);
      _endpoints = endpoints;
      _problem = null;
    });
    _releasePhone();
    widget.onPreferences(settings);
  }

  Future<void> _poll() async {
    final generation = _loadGeneration;
    _polling = true;
    try {
      final r = await Future.wait([
        _core.request('get_status'),
        _core.request('get_engine_status'),
        _core.request('get_logs'),
        _core.request('get_system_proxy_status'),
        if (_caps['automatic'] == true) _core.request('auto_status'),
      ]);
      if (mounted && generation == _loadGeneration)
        setState(() {
          _status = Map<String, dynamic>.from(r[0] as Map);
          _engine = Map<String, dynamic>.from(r[1] as Map);
          _logs = r[2] as List;
          _systemProxy = Map<String, dynamic>.from(r[3] as Map);
          if (r.length > 4) _auto = Map<String, dynamic>.from(r[4] as Map);
          _measureSpeed();
        });
      _releasePhone();
    } catch (e) {
      if (mounted && generation == _loadGeneration)
        setState(() {
          _problem = message(e);
          _status = {'state': 'disconnected'};
          _engine = {};
          _meter.reset();
        });
    } finally {
      _polling = false;
    }
  }

  /// Android may stop the app again once nothing is connected.
  void _releasePhone() {
    if (!_busy && _status['state'] == 'disconnected') Phone.end();
  }

  void _measureSpeed() {
    final source = automatic
        ? _auto
        : _engine['telemetry'] == true
        ? _engine
        : null;
    if (!connected || source == null) {
      _meter.reset();
      return;
    }
    _meter.add(
      source['upload'] as num? ?? 0,
      source['download'] as num? ?? 0,
      _clock.elapsed,
    );
  }

  void notify(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _keepSystemProxy() async {
    final keep = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('keepSystemProxy')),
        content: Text(tr('keepSystemProxyConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            key: const ValueKey('confirm-keep-system-proxy'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('keepSystemProxy')),
          ),
        ],
      ),
    );
    if (keep == true && mounted)
      await _act('keep_system_proxy_settings', {'confirm': true});
  }

  Future<Object?> _act(
    String method, [
    Map<String, Object?>? params,
    void Function(String code)? onFailure,
  ]) async {
    if (_busy) return null;
    setState(() {
      _busy = true;
      _operation = method;
      _cancellingOperation = false;
    });
    try {
      Object? result;
      if (CoreClient.canCancel(method)) {
        final operation = _core.beginRequest(method, params);
        setState(() => _pendingOperation = operation);
        result = await operation.result;
      } else {
        result = await _core.request(method, params);
      }
      await _reload();
      return result;
    } catch (e) {
      if (e is CoreFailure && e.code == 'request_cancelled') {
        try {
          await _reload();
        } catch (_) {}
      } else if (e is CoreFailure && onFailure != null) {
        onFailure(e.code);
      } else if (e is! CoreFailure || e.code != 'connection_cancelled') {
        notify(message(e));
      }
    } finally {
      if (mounted && _operation == method) {
        setState(() {
          _busy = false;
          _operation = null;
          _pendingOperation = null;
          _cancellingOperation = false;
        });
      }
    }
    return null;
  }

  Future<void> _cancelBackgroundOperation() async {
    final operation = _pendingOperation;
    if (operation == null || _cancellingOperation) return;
    setState(() => _cancellingOperation = true);
    try {
      await operation.cancel();
    } catch (e) {
      notify(message(e));
      if (mounted && _pendingOperation == operation) {
        setState(() => _cancellingOperation = false);
      }
    }
  }

  /// Asks for the consent of the free networks once.
  Future<void> _prepareAutomatic() async {
    if (_consentAsked || _auto['consent_accepted'] == true) return;
    _consentAsked = true;
    try {
      final listing = await _core.request('list_free_sources');
      if (!mounted || listing is! Map) return;
      final sources = (listing['sources'] as List)
          .whereType<Map<dynamic, dynamic>>();
      final source = sources.where((s) => s['consent_required'] == true);
      if (source.isEmpty) return;
      final yes = await askFreeConsent(
        context,
        listing['consent'],
        widget.language == 'fa',
        tr,
      );
      if (yes != true) return;
      for (final s in source) {
        await _core.request('set_free_source_enabled', {
          'id': s['id'],
          'enabled': true,
          'accept_consent': true,
        });
      }
      if (mounted) await _reload();
    } catch (e) {
      notify(message(e));
    }
  }

  Future<void> _toggle() async {
    if (connecting) {
      setState(() => _operation = 'disconnect');
      try {
        await _core.request('disconnect');
        await _reload();
      } catch (e) {
        notify(message(e));
      } finally {
        if (mounted)
          setState(() {
            _busy = false;
            _operation = null;
          });
      }
      return;
    }
    if (_busy) return;
    if (!connected &&
        _status['state'] != 'disconnecting' &&
        !automatic &&
        (_caps['engine_available'] != true || selected == null))
      return;
    final leaving = connected || _status['state'] == 'disconnecting';
    // The own profile needs no consent.
    if (!leaving && automatic && !ownOnly) await _prepareAutomatic();
    if (!mounted) return;
    if (!leaving &&
        Phone.active &&
        !await Phone.begin(vpn: _settings['mode'] == 'vpn')) {
      notify(tr('vpn_denied'));
      return;
    }
    if (!mounted) return;
    await _act(
      leaving
          ? 'disconnect'
          : automatic
          ? 'auto_connect'
          : 'connect',
    );
  }

  Future<String?> askText(
    String title, {
    String value = '',
    int lines = 1,
  }) async {
    final c = TextEditingController(text: value);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 460,
          child: TextField(
            controller: c,
            autofocus: true,
            maxLines: lines,
            autocorrect: false,
            enableSuggestions: false,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(tr('save')),
          ),
        ],
      ),
    );
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 350), c.dispose),
    );
    return result;
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _pulse.dispose();
    unawaited(_core.close());
    super.dispose();
  }

  Future<void> _import() async {
    if (_busy || _caps['profile_import'] != true) return;
    final request = await showDialog<ProfileRequest>(
      context: context,
      builder: (_) => AddProfileDialog(
        tr: tr,
        notify: notify,
        askPath: () => askText(tr('filePath')),
      ),
    );
    if (request != null && mounted) await _act(request.method, request.values);
  }

  /// Finds a working method for one profile and measures it.
  Future<void> _testProfile(String id) async {
    if (_busy) return;
    setState(() {
      _testedProfile = id;
      _speeds.remove(id);
    });
    final result = await _act('test_profile', {'id': id}, (code) {
      if (mounted) setState(() => _speeds[id] = code);
    });
    if (!mounted) return;
    setState(() {
      _testedProfile = null;
      if (result is Map) _speeds[id] = Map<String, dynamic>.from(result);
    });
  }

  Future<void> _editConfig(Map<String, dynamic> p) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ConfigEditor(
        core: _core,
        profile: {...p},
        tr: tr,
        editable: editable,
      ),
    );
    if (!mounted) return;
    // The old numbers belong to the old settings.
    final before = p['updated_at'];
    try {
      await _reload();
    } catch (e) {
      notify(message(e));
    }
    for (final now in _profiles) {
      if (now['id'] == p['id'] && now['updated_at'] != before && mounted) {
        setState(() => _speeds.remove(p['id']));
      }
    }
  }

  Future<void> _profileAction(String action, Map p) async {
    // The old numbers belong to the old servers.
    if (action != 'rename') _speeds.remove(p['id']);
    switch (action) {
      case 'rename':
        final text = await askText(tr('rename'), value: p['name'] as String);
        if (text != null)
          await _act('rename_profile', {'id': p['id'], 'name': text});
      case 'edit':
        final text = await askText(tr('payload'), lines: 8);
        if (text != null)
          await _act('edit_profile', {'id': p['id'], 'payload': text});
      case 'refresh':
        await _act('refresh_profile', {'id': p['id']});
      case 'delete':
        final yes = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(tr('confirmDelete')),
            content: Text(p['name'] as String),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr('delete')),
              ),
            ],
          ),
        );
        if (yes == true) await _act('delete_profile', {'id': p['id']});
    }
  }

  void _navigate(int page) => setState(() => _page = page);

  @override
  Widget build(BuildContext context) {
    final animate =
        _uiActive &&
        _page == 0 &&
        connecting &&
        _settings.isNotEmpty &&
        _settings['onboarding_complete'] != false &&
        _problem == null &&
        _settings['reduce_animations'] != true &&
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.reduceMotionOf(context);
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!animate && _pulse.isAnimating) {
      _pulse.stop();
    }
    if (_busy && _settings.isEmpty) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppMark(size: 72),
              SizedBox(height: 16),
              Text('IranVPN'),
              SizedBox(height: 24),
              CircularProgressIndicator(),
            ],
          ),
        ),
      );
    }
    if (_settings['onboarding_complete'] == false) {
      return OnboardingFlow(
        settings: _settings,
        caps: _caps,
        busy: _busy,
        error: _problem,
        onLanguagePreview: (language) =>
            widget.onPreferences({..._settings, 'language': language}),
        onRetry: () => unawaited(_start()),
        onComplete: (choice) async {
          final result = await _act('complete_onboarding', choice);
          if (result is! Map || !mounted) return false;
          // Every free source is on from the start, so the terms of three of
          // them are asked now and not at the first connection.
          if (automatic && !ownOnly) unawaited(_prepareAutomatic());
          return true;
        },
      );
    }
    const navPages = [0, 1, 5, 4];
    const navKeys = ['home', 'profiles', 'logs', 'settings'];
    const navIcons = [
      Icons.home_rounded,
      Icons.notes_rounded,
      Icons.monitor_heart_rounded,
      Icons.tune_rounded,
    ];
    // Pages that are opened from another one belong to it.
    final parent = switch (_page) {
      2 || 7 => 0,
      3 || 6 || 8 => 4,
      _ => null,
    };
    const titles = [
      'home',
      'profiles',
      'proxies',
      'routing',
      'settings',
      'logs',
      'about',
      'places',
      'apps',
    ];
    final pages = [
      _home,
      _profilePage,
      _proxyPage,
      _routingPage,
      _settingsPage,
      _logPage,
      _aboutPage,
      _placesPage,
      () => _constrain(AppsPage(tr: tr, connected: connected)),
    ];
    final page = Scaffold(
      appBar: AppBar(
        leading: parent == null
            ? null
            : BackButton(onPressed: () => _navigate(parent)),
        title: _page == 0 ? const Text('IranVPN') : Text(tr(titles[_page])),
        actions: [
          if (_page == 0 || _page == 1)
            IconButton(
              tooltip: tr('add'),
              icon: Icon(
                Icons.add_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
              onPressed: _caps['profile_import'] == true && !_busy
                  ? _import
                  : null,
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          if (_busy && !connecting && _operation != 'disconnect')
            const LinearProgressIndicator(minHeight: 2),
          if (_pendingOperation != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(operationLabel)),
                    TextButton.icon(
                      key: const ValueKey('cancel-background-operation'),
                      onPressed: _cancellingOperation
                          ? null
                          : _cancelBackgroundOperation,
                      icon: const Icon(Icons.close, size: 18),
                      label: Text(
                        tr(_cancellingOperation ? 'cancelling' : 'cancel'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (proxyRecovery)
            MaterialBanner(
              key: const ValueKey('system-proxy-recovery-banner'),
              forceActionsBelow: true,
              content: Text(
                tr(
                  _systemProxy['code'] == 'preferences_changed'
                      ? (_systemProxy['can_keep_current'] == true
                            ? 'system_proxy_changed'
                            : 'system_proxy_owned_conflict')
                      : 'system_proxy_recovery_required',
                ),
              ),
              actions: [
                TextButton(
                  key: const ValueKey('recover-system-proxy'),
                  onPressed:
                      !_busy && !connected && _systemProxy['ready'] == true
                      ? () => unawaited(_act('recover_system_proxy'))
                      : null,
                  child: Text(tr('recoverSystemProxy')),
                ),
                if (_systemProxy['code'] == 'preferences_changed' &&
                    _systemProxy['can_keep_current'] == true)
                  TextButton(
                    key: const ValueKey('keep-system-proxy'),
                    onPressed:
                        !_busy && !connected && _systemProxy['ready'] == true
                        ? _keepSystemProxy
                        : null,
                    child: Text(tr('keepSystemProxy')),
                  ),
              ],
            ),
          if (_problem != null)
            MaterialBanner(
              content: Text(_problem!),
              actions: [
                TextButton(
                  onPressed: _busy ? null : _start,
                  child: Text(tr('retry')),
                ),
              ],
            ),
          // A key per page, so that a page never inherits a scroll position.
          Expanded(
            child: KeyedSubtree(key: ValueKey(_page), child: pages[_page]()),
          ),
        ],
      ),
    );
    return PopScope(
      // Back leads home first. The app stays connected after it is left.
      canPop: !Phone.active || _page == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _navigate(parent ?? 0);
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyI, control: true): () =>
              unawaited(_import()),
          const SingleActivator(LogicalKeyboardKey.keyR, control: true): () =>
              unawaited(_act('get_status')),
          const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
              _navigate(4),
          const SingleActivator(LogicalKeyboardKey.keyL, control: true): () =>
              _navigate(5),
          const SingleActivator(LogicalKeyboardKey.keyP, control: true): () =>
              _navigate(2),
          const SingleActivator(LogicalKeyboardKey.keyH, control: true): () =>
              _navigate(0),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            body: page,
            bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SpeedStrip(meter: _meter, tr: tr),
                NavigationBar(
                  key: const ValueKey('main-navigation'),
                  selectedIndex: navPages.indexOf(parent ?? _page),
                  onDestinationSelected: (i) => _navigate(navPages[i]),
                  destinations: [
                    for (final (i, icon) in navIcons.indexed)
                      NavigationDestination(
                        icon: Icon(icon),
                        label: tr(navKeys[i]),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The country of the chosen connection, empty when the program chooses.
  String get _wantedCountry => '${_auto['wanted_country'] ?? ''}';

  Widget _placesPage() => _constrain(
    PlacesPage(
      core: _core,
      tr: tr,
      persian: widget.language == 'fa',
      own: '${selected?['name'] ?? ''}',
      enabled: !_busy && _problem == null && !proxyRecovery,
      prepare: () async {
        if (!ownOnly) await _prepareAutomatic();
      },
      onChoose: (id) async {
        final saved = await _act('choose_place', {'id': id});
        if (saved == null || id.isEmpty || connected || !mounted) return;
        _navigate(0);
        await _toggle();
      },
    ),
  );

  Widget _aboutPage() => Center(
    child: SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppMark(size: 120),
            const SizedBox(height: 24),
            Text('IranVPN', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            const Text(appVersion, textDirection: TextDirection.ltr),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                tr('aboutTagline'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 24),
            ListTile(
              key: const ValueKey('about-telegram'),
              leading: const Icon(Icons.send_rounded, color: Neon.cyan),
              title: Text(tr('telegramChannel')),
              onTap: () => _openLink('https://t.me/DEV_ENV_tech'),
            ),
            ListTile(
              key: const ValueKey('about-youtube'),
              leading: const Icon(
                Icons.smart_display_rounded,
                color: Neon.rose,
              ),
              title: Text(tr('youtubeChannel')),
              onTap: () => _openLink('https://www.youtube.com/@DEV_ENV_i'),
            ),
          ],
        ),
      ),
    ),
  );

  /// Opens a fixed address of ours in the browser of the user.
  Future<void> _openLink(String url) async {
    try {
      if (Phone.active) {
        if (await Phone.channel.invokeMethod<bool>('open_link', url) == true) {
          return;
        }
        throw const ProcessException('open_link', []);
      }
      await Process.run('rundll32', ['url.dll,FileProtocolHandler', url]);
    } on ProcessException {
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('copied'))));
      }
    }
  }

  Widget _constrain(Widget child, {double width = 520}) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: child,
    ),
  );
  Widget _heading(String label) => Padding(
    padding: const EdgeInsetsDirectional.only(top: 20, bottom: 6, start: 4),
    child: Text(tr(label), style: Theme.of(context).textTheme.titleMedium),
  );
  Future<void> _profileChooser() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 456),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            ListTile(
              title: Text(
                tr('profiles'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              trailing: IconButton(
                tooltip: tr('add'),
                icon: const Icon(Icons.add_rounded),
                onPressed: _caps['profile_import'] == true && editable
                    ? () {
                        Navigator.pop(ctx);
                        unawaited(_import());
                      }
                    : null,
              ),
            ),
            if (_profiles.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(tr('empty')),
              ),
            for (final p in _profiles)
              ListTile(
                leading: Icon(
                  p['id'] == _status['active_profile']
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                ),
                title: Text(
                  p['name'] as String,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text('${p['endpoint_count']} ${tr('servers')}'),
                onTap: editable
                    ? () {
                        Navigator.pop(ctx);
                        unawaited(_act('set_active_profile', {'id': p['id']}));
                      }
                    : null,
              ),
            if (selected != null)
              ListTile(
                leading: const Icon(Icons.dns_rounded),
                title: Text(tr('proxies')),
                onTap: () {
                  Navigator.pop(ctx);
                  _navigate(2);
                },
              ),
            ListTile(
              leading: const Icon(Icons.view_list_rounded),
              title: Text(tr('manageProfiles')),
              onTap: () {
                Navigator.pop(ctx);
                _navigate(1);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _homeProfile(Map<String, dynamic> profile) {
    final info = profile['subscription'] as Map?;
    final total = (info?['total'] as num? ?? 0).toDouble();
    final used =
        (info?['upload'] as num? ?? 0) + (info?['download'] as num? ?? 0);
    return Card(
      child: IntrinsicHeight(
        child: Row(
          children: [
            SizedBox(
              width: 56,
              child: IconButton(
                tooltip: tr(
                  profile['is_subscription'] == true ? 'refresh' : 'profiles',
                ),
                onPressed: _busy
                    ? null
                    : profile['is_subscription'] == true
                    ? () => unawaited(
                        _act('refresh_profile', {'id': profile['id']}),
                      )
                    : _profileChooser,
                icon: Icon(
                  profile['is_subscription'] == true
                      ? Icons.sync_rounded
                      : Icons.more_vert_rounded,
                ),
              ),
            ),
            VerticalDivider(
              width: 1,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            Expanded(
              child: InkWell(
                onTap: _profileChooser,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              profile['name'] as String,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down_rounded),
                        ],
                      ),
                      if (info != null) ...[
                        const SizedBox(height: 7),
                        LinearProgressIndicator(
                          value: total > 0 ? (used / total).clamp(0, 1) : 0,
                          minHeight: 3,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${bytes(used)} / ${total > 0 ? bytes(total) : '∞'}',
                                textDirection: TextDirection.ltr,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            if (info['expires_at'] != null)
                              Text(
                                (info['expires_at'] as String).split('T').first,
                                style: Theme.of(context).textTheme.bodySmall,
                                textDirection: TextDirection.ltr,
                              ),
                          ],
                        ),
                      ] else
                        Text(
                          '${profile['endpoint_count']} ${tr('servers')}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _home() {
    final operating = connecting || _operation == 'disconnect';
    final canConnect =
        connecting ||
        !_busy &&
            _problem == null &&
            (connected ||
                _status['state'] == 'disconnecting' ||
                automatic && !proxyRecovery ||
                _caps['engine_available'] == true &&
                    selected != null &&
                    !proxyRecovery &&
                    modeEnabled(_settings['mode'] as String? ?? 'proxy'));
    final label = operating
        ? tr(_operation == 'disconnect' ? 'disconnecting' : 'connecting')
        : _status['state'] == 'disconnecting'
        ? tr('retryDisconnect')
        : connected
        ? tr('connected')
        : tr('connect');
    final total = _auto['total'] as num? ?? 0;
    final theme = Theme.of(context);
    Widget hint(String text, {Key? key}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Text(
        text,
        key: key,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(color: Neon.quiet),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) => _constrain(
        SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (selected != null && !automatic)
                  _homeProfile(selected!)
                else
                  const SizedBox.shrink(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConnectionFace(
                        animation: _pulse,
                        connected: connected,
                        partial: automatic && _auto['state'] == 'limited',
                        busy: operating,
                        progress: _operation == 'auto_connect' && total > 0
                            ? ((_auto['tried'] as num? ?? 0) / total).clamp(
                                0.0,
                                1.0,
                              )
                            : 0,
                        onPressed: canConnect ? _toggle : null,
                        label: label,
                        size: (constraints.maxHeight * (connected ? .3 : .37))
                            .clamp(120.0, 200.0),
                      ),
                      const SizedBox(height: 18),
                      Text(label, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 2),
                      if (automatic) ...[
                        hint(
                          autoStateText(_auto, tr, ownOnly: ownOnly),
                          key: const ValueKey('auto-state'),
                        ),
                        BackgroundLine(
                          auto: _auto,
                          tr: tr,
                          onTap: () => _navigate(5),
                        ),
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                            if (selected != null)
                              TextButton.icon(
                                key: const ValueKey('home-configs'),
                                onPressed: () => _navigate(1),
                                icon: const Icon(
                                  Icons.layers_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  '\u2068${selected!['name']}\u2069${tr(ownOnly ? 'configsOwnShort' : 'configsAllShort')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            TextButton.icon(
                              key: const ValueKey('home-places'),
                              onPressed: () => _navigate(7),
                              icon: const Icon(Icons.public_rounded, size: 18),
                              label: Text(
                                '${tr('placeShort')} ${_wantedCountry.isEmpty ? tr('placeAutoShort') : countryName(_wantedCountry, widget.language == 'fa')}',
                              ),
                            ),
                          ],
                        ),
                      ] else if (selected == null)
                        TextButton(
                          onPressed: _profileChooser,
                          child: Text(tr('selectProfile')),
                        )
                      else if (_caps['engine_available'] != true)
                        hint(tr('engineMissing')),
                      if (_caps['profile_import'] != true)
                        hint(tr('storageUnavailable')),
                    ],
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (connected && automatic)
                      AutoCard(
                        auto: _auto,
                        tr: tr,
                        own: '${selected?['name'] ?? ''}',
                      )
                    else if (connected)
                      Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.dns_rounded,
                            color: Neon.cyan,
                          ),
                          title: Text(
                            tr(
                              _engine['selected'] == 'auto'
                                  ? 'auto'
                                  : 'selectedEndpoint',
                            ),
                          ),
                          subtitle: Text(tr('verified')),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _navigate(2),
                        ),
                      ),
                    if (connected) SpeedGraph(meter: _meter),
                    const SizedBox(height: 8),
                    NeonSegments<String>(
                      key: const ValueKey('mode-picker'),
                      values: {
                        for (final mode in [
                          'vpn',
                          if (!Phone.active) 'system_proxy',
                          'proxy',
                        ])
                          mode: tr('${mode}_tab'),
                      },
                      selected: _settings['mode'] as String? ?? 'proxy',
                      available: modeEnabled,
                      enabled: !_busy && _problem == null && !proxyRecovery,
                      onSelected: (mode) => unawaited(_changeMode(mode)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A change while connected ends the connection and starts it again,
  /// because the core never moves a running session to another mode.
  Future<void> _changeMode(String mode) =>
      _changeConnection({'mode': mode, 'mode_chosen': true});

  /// Saves a choice about the connection. An active one is made again with it.
  Future<void> _changeConnection(Map<String, Object?> choice) async {
    final again = connected;
    if (again) {
      await _act('disconnect');
      if (!mounted || connected || _status['state'] == 'disconnecting') return;
    }
    final saved = await _act('set_settings', {..._settings, ...choice});
    if (again && saved != null && mounted) await _toggle();
  }

  Widget _configChoice() {
    final theme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('configChoice'), style: theme.titleSmall),
            const SizedBox(height: 10),
            NeonSegments<bool>(
              key: const ValueKey('config-choice'),
              values: {true: tr('configsOwn'), false: tr('configsAll')},
              selected: ownOnly,
              enabled: !_busy && _problem == null && !proxyRecovery,
              onSelected: (own) =>
                  unawaited(_changeConnection({'own_only': own})),
            ),
            const SizedBox(height: 10),
            Text(
              tr(ownOnly ? 'configsOwnHint' : 'configsAllHint'),
              key: const ValueKey('config-choice-hint'),
              style: theme.bodySmall?.copyWith(color: Neon.quiet),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profilePage() {
    final shown = _profiles
        .where(
          (p) => (p['name'] as String).toLowerCase().contains(
            _query.toLowerCase(),
          ),
        )
        .toList();
    return _constrain(
      ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    labelText: tr('search'),
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 12),
              NeonButton(
                onPressed: _caps['profile_import'] == true && !_busy
                    ? _import
                    : null,
                icon: Icons.add_rounded,
                label: tr('add'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (automatic && selected != null) _configChoice(),
          if (_profiles.isEmpty)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Text(
                tr(_caps['automatic'] == true ? 'emptyOwn' : 'empty'),
                textAlign: TextAlign.center,
              ),
            ),
          for (final raw in shown)
            Builder(
              builder: (context) {
                final p = Map<String, dynamic>.from(raw as Map);
                final isActive = p['id'] == _status['active_profile'];
                return Card(
                  child: Column(
                    children: [
                      ListTile(
                        selected: isActive,
                        leading: Icon(
                          isActive ? Icons.check_circle : Icons.layers_outlined,
                        ),
                        title: Text(p['name'] as String),
                        subtitle: Text(
                          '${p['endpoint_count']} ${tr('servers')} · ${(p['protocols'] as List).join(', ')}',
                        ),
                        onTap: editable
                            ? () => _act('set_active_profile', {'id': p['id']})
                            : null,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (automatic)
                              _testedProfile == p['id']
                                  ? const SizedBox.square(
                                      dimension: 48,
                                      child: Padding(
                                        padding: EdgeInsets.all(14),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  : IconButton(
                                      key: ValueKey('test-${p['id']}'),
                                      tooltip: tr('testProfile'),
                                      onPressed: _busy || _problem != null
                                          ? null
                                          : () => unawaited(
                                              _testProfile(p['id'] as String),
                                            ),
                                      icon: const Icon(Icons.speed_rounded),
                                    ),
                            IconButton(
                              key: ValueKey('settings-${p['id']}'),
                              tooltip: tr('configSettings'),
                              onPressed: _busy || _problem != null
                                  ? null
                                  : () => unawaited(_editConfig(p)),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            PopupMenuButton<String>(
                              enabled: !_busy,
                              onSelected: (action) =>
                                  unawaited(_profileAction(action, p)),
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Text(tr('rename')),
                                ),
                                if (p['is_subscription'] == true)
                                  PopupMenuItem(
                                    value: 'refresh',
                                    enabled: editable,
                                    child: Text(tr('refresh')),
                                  ),
                                PopupMenuItem(
                                  value: 'edit',
                                  enabled: editable,
                                  child: Text(tr('edit')),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  enabled: editable,
                                  child: Text(tr('delete')),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Below the row, where it has the whole width.
                      if (_speeds[p['id']] case final Object speed)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: ProfileSpeed(
                            key: ValueKey('speed-of-${p['id']}'),
                            result: speed,
                            tr: tr,
                          ),
                        ),
                      if (p['subscription'] is Map)
                        _quota(
                          Map<String, dynamic>.from(p['subscription'] as Map),
                        ),
                    ],
                  ),
                );
              },
            ),
          if (_caps['automatic'] == true && _query.isEmpty)
            FreeSources(
              core: _core,
              persian: widget.language == 'fa',
              tr: tr,
              embedded: true,
            ),
        ],
      ),
    );
  }

  String bytes(num n) {
    if (n < 1024) return '$n B';
    final unit = (math.log(n) / math.log(1024)).floor().clamp(0, 4).toInt();
    return '${(n / math.pow(1024, unit)).toStringAsFixed(1)} ${['B', 'KiB', 'MiB', 'GiB', 'TiB'][unit]}';
  }

  Widget _quota(Map<String, dynamic> q) {
    final used = (q['upload'] as num? ?? 0) + (q['download'] as num? ?? 0),
        total = q['total'] as num? ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (total > 0)
            LinearProgressIndicator(
              value: (used / total).clamp(0.0, 1.0).toDouble(),
            ),
          const SizedBox(height: 8),
          Text(
            '${tr('used')}: ${bytes(used)} / ${total > 0 ? bytes(total) : tr('unlimited')}',
          ),
          if (q['expires_at'] != null)
            Text(
              '${tr('expiry')}: ${q['expires_at'].toString().split('T').first}',
            ),
        ],
      ),
    );
  }

  Future<void> _testProxy(String id) async {
    final result = await _act('test_endpoint', {'id': id});
    if (result is Map && result['delay'] is num)
      notify('${result['delay']} ms');
  }

  Future<void> _proxyDetails(Map<String, dynamic> endpoint) async {
    final result = await _act('get_endpoint_details', {
      'profile_id': _status['active_profile'],
      'id': endpoint['id'],
    });
    if (!mounted || result is! Map) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('endpoint-details-dialog'),
        scrollable: true,
        title: Text(EndpointView.title(endpoint, tr('servers'))),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${tr('protocol')}: ${result['protocol']}'),
              Text('${tr('transport')}: ${result['transport']}'),
              for (final key in ['tls', 'reality', 'utls', 'multiplex'])
                Text(
                  '${tr(key)}: ${tr(result[key] == true ? 'enabled' : 'disabled')}',
                ),
              const SizedBox(height: 16),
              if (result['insecure'] == true)
                Text(
                  tr('insecureTlsWarning'),
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              if (result['converted'] != true)
                Text(
                  tr('unsupportedEndpointOptions'),
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
              const SizedBox(height: 8),
              Text(tr('endpointConfigurationHint')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('close')),
          ),
        ],
      ),
    );
  }

  Widget _proxyPage() {
    final shown = EndpointView.rows(
      _endpoints,
      sort: _settings['proxy_sort'] as String? ?? 'original',
      query: _proxyQuery,
      fallback: tr('servers'),
      delays: _engine['delays'] as Map? ?? const {},
      selected: _engine['selected'] as String?,
    );
    return _constrain(
      ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          if (selected == null) Text(tr('selectProfile')),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: const ValueKey('proxy-search'),
                  initialValue: _proxyQuery,
                  maxLength: 160,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: tr('searchServers'),
                    counterText: '',
                  ),
                  onChanged: (value) => setState(() => _proxyQuery = value),
                ),
              ),
              PopupMenuButton<String>(
                key: const ValueKey('proxy-sort'),
                tooltip: tr('sortServers'),
                enabled: !_busy,
                initialValue: _settings['proxy_sort'] as String? ?? 'original',
                icon: const Icon(Icons.sort),
                onSelected: (value) =>
                    unawaited(_act('set_proxy_sort', {'sort': value})),
                itemBuilder: (_) => [
                  for (final sort in [
                    'original',
                    'name',
                    'country',
                    'delay',
                    'protocol',
                    'selected',
                  ])
                    CheckedPopupMenuItem(
                      value: sort,
                      checked: (_settings['proxy_sort'] ?? 'original') == sort,
                      child: Text(tr('sort_$sort')),
                    ),
                ],
              ),
            ],
          ),
          ListTile(
            leading: Icon(
              (_engine['selected'] ?? 'auto') == 'auto'
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
            ),
            title: Text(tr('auto')),
            subtitle: Text(tr('verifyHint')),
            onTap: connected && !_busy
                ? () => _act('select_endpoint', {'id': 'auto'})
                : null,
          ),
          if (shown.isEmpty && _endpoints.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(tr('noMatchingServers')),
            ),
          for (final endpoint in shown)
            Card(
              key: ValueKey('endpoint-row-${endpoint['id']}'),
              child: ListTile(
                leading: Icon(
                  _engine['selected'] == endpoint['id']
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                title: Text(EndpointView.title(endpoint, tr('servers'))),
                subtitle: Text(
                  '${endpoint['protocol']}${(_engine['delays'] as Map?)?[endpoint['id']] != null ? ' · ${(_engine['delays'] as Map)[endpoint['id']]} ms' : ''}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: ValueKey('endpoint-details-${endpoint['id']}'),
                      tooltip: tr('serverDetails'),
                      onPressed: !_busy
                          ? () => unawaited(_proxyDetails(endpoint))
                          : null,
                      icon: const Icon(Icons.info_outline),
                    ),
                    IconButton(
                      tooltip: tr('testingProxy'),
                      onPressed: connected && !_busy
                          ? () => _testProxy(endpoint['id'] as String)
                          : null,
                      icon: const Icon(Icons.speed),
                    ),
                  ],
                ),
                onTap: connected && !_busy
                    ? () => _act('select_endpoint', {'id': endpoint['id']})
                    : null,
              ),
            ),
          if (!connected)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(tr('disconnected')),
            ),
        ],
      ),
    );
  }

  Widget _routingPage() => _constrain(
    ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Wrap(
          spacing: 12,
          children: [
            FilledButton.icon(
              onPressed: editable ? () => _ruleDialog() : null,
              icon: const Icon(Icons.add),
              label: Text(tr('addRule')),
            ),
            TextButton.icon(
              key: const ValueKey('export-rules'),
              onPressed: !_busy ? _exportRules : null,
              icon: const Icon(Icons.copy),
              label: Text(tr('exportRules')),
            ),
            TextButton.icon(
              key: const ValueKey('import-rules'),
              onPressed: editable ? _importRules : null,
              icon: const Icon(Icons.file_upload_outlined),
              label: Text(tr('importRules')),
            ),
            TextButton.icon(
              key: const ValueKey('reset-rules'),
              onPressed: editable && _rules.isNotEmpty ? _resetRules : null,
              icon: const Icon(Icons.delete_sweep_outlined),
              label: Text(tr('resetRules')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(tr('ruleHint')),
        if (_rules.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(tr('rulesEmpty')),
          ),
        for (var i = 0; i < _rules.length; i++) _ruleTile(i),
      ],
    ),
  );
  Future<void> _saveRules(List<dynamic> rules) =>
      _act('set_rules', {'rules': rules});
  Widget _ruleTile(int i) {
    final r = Map<String, dynamic>.from(_rules[i] as Map);
    return Card(
      child: Column(
        children: [
          SwitchListTile(
            title: Text('${i + 1} · ${tr(r['action'] as String)}'),
            subtitle: Text(
              [
                'domains',
                'suffixes',
                'destination_cidrs',
                'processes',
              ].expand((k) => (r[k] as List? ?? []).cast<String>()).join(', '),
            ),
            value: r['enabled'] == true,
            onChanged: editable
                ? (v) {
                    final next = [..._rules];
                    next[i] = {...r, 'enabled': v};
                    unawaited(_saveRules(next));
                  }
                : null,
          ),
          Wrap(
            children: [
              IconButton(
                tooltip: tr('edit'),
                onPressed: editable ? () => _ruleDialog(index: i) : null,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                onPressed: editable && i > 0
                    ? () {
                        final next = [..._rules];
                        final value = next.removeAt(i);
                        next.insert(i - 1, value);
                        unawaited(_saveRules(next));
                      }
                    : null,
                icon: const Icon(Icons.arrow_upward),
              ),
              IconButton(
                onPressed: editable && i < _rules.length - 1
                    ? () {
                        final next = [..._rules];
                        final value = next.removeAt(i);
                        next.insert(i + 1, value);
                        unawaited(_saveRules(next));
                      }
                    : null,
                icon: const Icon(Icons.arrow_downward),
              ),
              IconButton(
                key: ValueKey('duplicate-rule-${r['id']}'),
                tooltip: tr('duplicateRule'),
                onPressed: editable
                    ? () => _act('duplicate_rule', {'id': r['id']})
                    : null,
                icon: const Icon(Icons.copy_all_outlined),
              ),
              IconButton(
                tooltip: tr('delete'),
                onPressed: editable
                    ? () {
                        final next = [..._rules]..removeAt(i);
                        unawaited(_saveRules(next));
                      }
                    : null,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _ruleDialog({int? index}) async {
    final existing = index == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(_rules[index] as Map);
    final fields = [
      'domains',
      'suffixes',
      'keywords',
      'regexes',
      'destination_cidrs',
      'source_cidrs',
      'destination_ports',
      'source_ports',
      'networks',
      'protocols',
      'processes',
      'process_paths',
    ];
    final controls = {
      for (final f in fields)
        f: TextEditingController(text: (existing[f] as List? ?? []).join(', ')),
    };
    var action = existing['action'] as String? ?? 'proxy';
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(tr('addRule')),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: action,
                    decoration: InputDecoration(labelText: tr('action')),
                    items: ['proxy', 'direct', 'block']
                        .map(
                          (v) => DropdownMenuItem(value: v, child: Text(tr(v))),
                        )
                        .toList(),
                    onChanged: (v) => update(() => action = v!),
                  ),
                  const SizedBox(height: 12),
                  Text(tr('ruleHint')),
                  for (final f in fields)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: TextField(
                        controller: controls[f],
                        enabled: !f.startsWith('process'),
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(labelText: tr(f)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('save')),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      try {
        final r = <String, dynamic>{
          'id':
              existing['id'] ??
              DateTime.now().microsecondsSinceEpoch.toRadixString(16),
          'enabled': existing['enabled'] ?? true,
          'action': action,
        };
        for (final f in fields) {
          final items = controls[f]!.text
              .split(RegExp(r'[,\n]'))
              .map((v) => v.trim())
              .where((v) => v.isNotEmpty)
              .toList();
          if (items.isNotEmpty)
            r[f] = f.endsWith('_ports') ? items.map(int.parse).toList() : items;
        }
        final next = [..._rules];
        if (index == null) {
          next.add(r);
        } else {
          next[index] = r;
        }
        await _saveRules(next);
      } catch (_) {
        notify(tr('invalid_rules'));
      }
    }
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        for (final c in controls.values) {
          c.dispose();
        }
      }),
    );
  }

  /// Everything takes effect at once. The core refuses a change of the port
  /// while a connection is active, so that row is locked then.
  Widget _settingsPage() {
    void change(String key, Object value) =>
        unawaited(_act('set_settings', {..._settings, key: value}));
    return _constrain(
      ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          _heading('language'),
          NeonSegments<String>(
            key: const ValueKey('setting-language'),
            values: const {'fa': 'فارسی', 'en': 'English'},
            selected: widget.language,
            enabled: !_busy,
            onSelected: (v) => change('language', v),
          ),
          DesktopPreferences(tr: tr, heading: _heading('windows')),
          _heading('more'),
          Card(
            child: Column(
              children: [
                if (Phone.active)
                  ListTile(
                    key: const ValueKey('open-apps'),
                    title: Text(tr('apps')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _navigate(8),
                  ),
                ListTile(
                  key: const ValueKey('mixed-port'),
                  title: Text(tr('mixed_port')),
                  trailing: Text('${_settings['mixed_port'] ?? ''}'),
                  enabled: editable,
                  onTap: () async {
                    final text = await askText(
                      tr('mixed_port'),
                      value: '${_settings['mixed_port']}',
                    );
                    if (text == null) return;
                    final port = int.tryParse(text.trim());
                    if (port == null) {
                      notify(tr('invalid_settings'));
                    } else {
                      change('mixed_port', port);
                    }
                  },
                ),
                ListTile(
                  key: const ValueKey('open-routing'),
                  title: Text(tr('routing')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _navigate(3),
                ),
                ListTile(
                  key: const ValueKey('open-about'),
                  title: Text(tr('about')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _navigate(6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _logPage() {
    return _constrain(
      ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          if (_caps['automatic'] == true)
            ReportCard(auto: _auto, core: _core, tr: tr),
          if (_logs.isNotEmpty) ...[
            Row(
              children: [
                Expanded(child: _heading('events')),
                TextButton(
                  onPressed: _busy ? null : () => _act('clear_logs'),
                  child: Text(tr('clear')),
                ),
              ],
            ),
            Card(
              child: Column(
                children: [
                  for (final event in _logs.reversed.take(50))
                    ListTile(
                      dense: true,
                      title: Text(eventText('${event['code']}', tr)),
                      trailing: Text(
                        clockText('${event['time']}'),
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
