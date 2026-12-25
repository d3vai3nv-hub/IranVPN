part of 'main.dart';

/// Countries that free and own servers are usually in, Persian and English.
/// The others are shown by their two letters.
const _countries = <String, List<String>>{
  'AE': ['امارات', 'United Arab Emirates'],
  'AF': ['افغانستان', 'Afghanistan'],
  'AL': ['آلبانی', 'Albania'],
  'AM': ['ارمنستان', 'Armenia'],
  'AR': ['آرژانتین', 'Argentina'],
  'AT': ['اتریش', 'Austria'],
  'AU': ['استرالیا', 'Australia'],
  'AZ': ['آذربایجان', 'Azerbaijan'],
  'BA': ['بوسنی', 'Bosnia'],
  'BD': ['بنگلادش', 'Bangladesh'],
  'BE': ['بلژیک', 'Belgium'],
  'BG': ['بلغارستان', 'Bulgaria'],
  'BH': ['بحرین', 'Bahrain'],
  'BR': ['برزیل', 'Brazil'],
  'BY': ['بلاروس', 'Belarus'],
  'CA': ['کانادا', 'Canada'],
  'CH': ['سوئیس', 'Switzerland'],
  'CL': ['شیلی', 'Chile'],
  'CN': ['چین', 'China'],
  'CO': ['کلمبیا', 'Colombia'],
  'CR': ['کاستاریکا', 'Costa Rica'],
  'CY': ['قبرس', 'Cyprus'],
  'CZ': ['چک', 'Czechia'],
  'DE': ['آلمان', 'Germany'],
  'DK': ['دانمارک', 'Denmark'],
  'DZ': ['الجزایر', 'Algeria'],
  'EC': ['اکوادور', 'Ecuador'],
  'EE': ['استونی', 'Estonia'],
  'EG': ['مصر', 'Egypt'],
  'ES': ['اسپانیا', 'Spain'],
  'FI': ['فنلاند', 'Finland'],
  'FR': ['فرانسه', 'France'],
  'GB': ['بریتانیا', 'United Kingdom'],
  'GE': ['گرجستان', 'Georgia'],
  'GR': ['یونان', 'Greece'],
  'HK': ['هنگ‌کنگ', 'Hong Kong'],
  'HR': ['کرواسی', 'Croatia'],
  'HU': ['مجارستان', 'Hungary'],
  'ID': ['اندونزی', 'Indonesia'],
  'IE': ['ایرلند', 'Ireland'],
  'IL': ['اسرائیل', 'Israel'],
  'IN': ['هند', 'India'],
  'IQ': ['عراق', 'Iraq'],
  'IR': ['ایران', 'Iran'],
  'IS': ['ایسلند', 'Iceland'],
  'IT': ['ایتالیا', 'Italy'],
  'JO': ['اردن', 'Jordan'],
  'JP': ['ژاپن', 'Japan'],
  'KE': ['کنیا', 'Kenya'],
  'KG': ['قرقیزستان', 'Kyrgyzstan'],
  'KH': ['کامبوج', 'Cambodia'],
  'KR': ['کرهٔ جنوبی', 'South Korea'],
  'KW': ['کویت', 'Kuwait'],
  'KZ': ['قزاقستان', 'Kazakhstan'],
  'LB': ['لبنان', 'Lebanon'],
  'LT': ['لیتوانی', 'Lithuania'],
  'LU': ['لوکزامبورگ', 'Luxembourg'],
  'LV': ['لتونی', 'Latvia'],
  'MA': ['مراکش', 'Morocco'],
  'MD': ['مولداوی', 'Moldova'],
  'ME': ['مونته‌نگرو', 'Montenegro'],
  'MK': ['مقدونیهٔ شمالی', 'North Macedonia'],
  'MN': ['مغولستان', 'Mongolia'],
  'MT': ['مالت', 'Malta'],
  'MX': ['مکزیک', 'Mexico'],
  'MY': ['مالزی', 'Malaysia'],
  'NG': ['نیجریه', 'Nigeria'],
  'NL': ['هلند', 'Netherlands'],
  'NO': ['نروژ', 'Norway'],
  'NZ': ['نیوزیلند', 'New Zealand'],
  'OM': ['عمان', 'Oman'],
  'PA': ['پاناما', 'Panama'],
  'PE': ['پرو', 'Peru'],
  'PH': ['فیلیپین', 'Philippines'],
  'PK': ['پاکستان', 'Pakistan'],
  'PL': ['لهستان', 'Poland'],
  'PT': ['پرتغال', 'Portugal'],
  'QA': ['قطر', 'Qatar'],
  'RO': ['رومانی', 'Romania'],
  'RS': ['صربستان', 'Serbia'],
  'RU': ['روسیه', 'Russia'],
  'SA': ['عربستان', 'Saudi Arabia'],
  'SE': ['سوئد', 'Sweden'],
  'SG': ['سنگاپور', 'Singapore'],
  'SI': ['اسلوونی', 'Slovenia'],
  'SK': ['اسلواکی', 'Slovakia'],
  'TH': ['تایلند', 'Thailand'],
  'TJ': ['تاجیکستان', 'Tajikistan'],
  'TM': ['ترکمنستان', 'Turkmenistan'],
  'TN': ['تونس', 'Tunisia'],
  'TR': ['ترکیه', 'Türkiye'],
  'TW': ['تایوان', 'Taiwan'],
  'UA': ['اوکراین', 'Ukraine'],
  'US': ['آمریکا', 'United States'],
  'UZ': ['ازبکستان', 'Uzbekistan'],
  'VE': ['ونزوئلا', 'Venezuela'],
  'VN': ['ویتنام', 'Vietnam'],
  'ZA': ['آفریقای جنوبی', 'South Africa'],
};

String countryName(String code, bool persian) =>
    _countries[code]?[persian ? 0 : 1] ?? code;

/// The connections that passed the complete test, each with the country that
/// sites see and its ping. A tap connects through that one.
class PlacesPage extends StatefulWidget {
  const PlacesPage({
    super.key,
    required this.core,
    required this.tr,
    required this.persian,
    required this.own,
    required this.enabled,
    required this.prepare,
    required this.onChoose,
  });
  final CoreClient core;
  final Translate tr;
  final bool persian, enabled;

  /// The name of the user's own profile.
  final String own;

  /// Runs before a search, for the consent that some free ones need.
  final Future<void> Function() prepare;

  /// An empty id lets the program choose.
  final Future<void> Function(String id) onChoose;
  @override
  State<PlacesPage> createState() => _PlacesPageState();
}

class _PlacesPageState extends State<PlacesPage> {
  Map<String, dynamic>? _list;
  String? _error;
  Timer? _timer;
  bool _busy = false;

  /// Countries in the order of the list. While the search runs new ones are
  /// added at the end, so that no row moves away under the pointer.
  List<String> _order = [];

  /// Countries whose other connections are shown too.
  final _open = <String>{};

  @override
  void initState() {
    super.initState();
    unawaited(_enter());
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!_busy) unawaited(_ask('list_places'));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _enter() async {
    await _ask('list_places');
    // An empty list helps nobody, so the first visit starts the search.
    if (mounted && _list != null && _places.isEmpty && !_searching) {
      await _find();
    }
  }

  List<Map<dynamic, dynamic>> get _places =>
      (_list?['places'] as List? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .toList();
  bool get _searching => _list?['searching'] == true;

  Future<void> _ask(String method) async {
    _busy = true;
    try {
      final value = await widget.core.request(method);
      if (mounted && value is Map) {
        setState(() {
          _list = Map<String, dynamic>.from(value);
          _error = null;
          final now = {for (final p in _places) _group(p)};
          _order = _searching
              ? [
                  ..._order.where(now.contains),
                  ...now.where((group) => !_order.contains(group)),
                ]
              : now.toList();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = widget.tr(e is CoreFailure ? e.code : 'error'));
      }
    } finally {
      _busy = false;
    }
  }

  /// The own ones stand first and alone; the free ones by country.
  String _group(Map<dynamic, dynamic> p) =>
      p['own'] == true ? 'own ${p['id']}' : '${p['country']}';

  Future<void> _find() async {
    await widget.prepare();
    if (mounted) await _ask('find_places');
  }

  Future<void> _choose(String id) async {
    await widget.onChoose(id);
    if (mounted) await _ask('list_places');
  }

  /// One row per country, its quickest connection, with the number of the
  /// others. The chosen one and the one in use are never hidden.
  Iterable<(Map<dynamic, dynamic>, int)> _rows(
    List<Map<dynamic, dynamic>> places,
    String chosen,
  ) sync* {
    final groups = <String, List<Map<dynamic, dynamic>>>{};
    for (final p in places) {
      groups.putIfAbsent(_group(p), () => []).add(p);
    }
    final order = [
      ..._order.where((group) => group.startsWith('own ')),
      ..._order.where((group) => !group.startsWith('own ')),
    ];
    for (final group in order) {
      final all = groups[group] ?? const [];
      for (final (i, p) in all.indexed) {
        final shown =
            i == 0 ||
            _open.contains(group) ||
            p['id'] == chosen ||
            p['current'] == true;
        if (shown) yield (p, i == 0 ? all.length - 1 : 0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = widget.tr;
    final small = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Neon.quiet);
    final places = _places;
    final chosen = '${_list?['chosen'] ?? ''}';
    final total = _list?['total'] as num? ?? 0;
    final tried = _list?['tried'] as num? ?? 0;
    Widget mark(bool on) => Icon(
      on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
      color: on ? Neon.cyan : Neon.quiet,
    );
    return ListView(
      key: const ValueKey('places'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _searching
                    ? '${tr('placesSearching')}${total > 0 ? ' \u2068$tried/$total\u2069' : ''}'
                    : tr(places.isEmpty ? 'placesNone' : 'placesHint'),
                key: const ValueKey('places-state'),
                style: small,
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              key: const ValueKey('find-places'),
              onPressed: _searching
                  ? () => unawaited(_ask('stop_places'))
                  : widget.enabled
                  ? () => unawaited(_find())
                  : null,
              icon: Icon(
                _searching ? Icons.stop_rounded : Icons.refresh_rounded,
                size: 18,
              ),
              label: Text(tr(_searching ? 'placesStop' : 'placesFind')),
            ),
          ],
        ),
        if (_searching)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: LinearProgressIndicator(
              minHeight: 3,
              value: total > 0 ? (tried / total).clamp(0.0, 1.0) : null,
            ),
          ),
        if (_error != null)
          Text(_error!, style: small?.copyWith(color: Neon.amber)),
        const SizedBox(height: 4),
        Card(
          child: ListTile(
            key: const ValueKey('place-auto'),
            leading: mark(chosen.isEmpty),
            title: Text(tr('placeAuto')),
            subtitle: Text(tr('placeAutoHint'), style: small),
            onTap: widget.enabled && chosen.isNotEmpty
                ? () => unawaited(_choose(''))
                : null,
          ),
        ),
        for (final (p, others) in _rows(places, chosen))
          Card(
            child: ListTile(
              key: ValueKey('place-${p['id']}'),
              dense: true,
              leading: mark(p['id'] == chosen),
              title: Text(
                countryName('${p['country']}', widget.persian),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              subtitle: Text(
                [
                  p['own'] == true && widget.own.isNotEmpty
                      ? widget.own
                      : tr('freeConfig'),
                  if (p['current'] == true) tr('placeCurrent'),
                ].map((part) => '\u2068$part\u2069').join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: p['current'] == true
                    ? small?.copyWith(color: Neon.mint)
                    : small,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (others > 0)
                    TextButton(
                      key: ValueKey('more-${p['country']}'),
                      onPressed: () => setState(() {
                        final group = _group(p);
                        if (!_open.remove(group)) _open.add(group);
                      }),
                      child: Text(
                        _open.contains(_group(p))
                            ? tr('placesLess')
                            : '\u2068+$others\u2069',
                      ),
                    ),
                  if ((p['latency_ms'] as num? ?? 0) > 0)
                    Text(
                      '${p['latency_ms']} ms',
                      textDirection: TextDirection.ltr,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: Neon.cyan),
                    ),
                ],
              ),
              onTap: widget.enabled
                  ? () => unawaited(_choose('${p['id']}'))
                  : null,
            ),
          ),
      ],
    );
  }
}
