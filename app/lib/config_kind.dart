import 'dart:convert';

/// What the user put into the config field of "Add profile".
enum ConfigKind {
  empty,
  link,
  subscription,
  json,
  clash,

  /// An address with http:// and no encryption.
  insecure,

  /// A subscription address together with other lines.
  mixed,
  unsupported,
}

class ConfigGuess {
  const ConfigGuess(
    this.kind, {
    this.protocols = const {},
    this.count = 0,
    this.scheme = '',
  });
  final ConfigKind kind;

  /// Protocols of the links, in the order of their first use.
  final Set<String> protocols;
  final int count;

  /// The scheme that no engine here can use.
  final String scheme;

  bool get usable => switch (kind) {
    ConfigKind.link ||
    ConfigKind.subscription ||
    ConfigKind.json ||
    ConfigKind.clash => true,
    _ => false,
  };
}

/// The links that the core accepts.
const _protocols = {
  'vless': 'VLESS',
  'vmess': 'VMess',
  'trojan': 'Trojan',
  'ss': 'Shadowsocks',
  'hysteria2': 'Hysteria2',
  'hy2': 'Hysteria2',
  'tuic': 'TUIC',
};
final _scheme = RegExp(r'^([A-Za-z][A-Za-z0-9+.-]*)://');

/// Names the type of a config with the same rules as the core. It only
/// chooses the way in; the core still checks every value.
ConfigGuess guessConfig(String raw) {
  final text = _trim(raw);
  if (text.isEmpty) return const ConfigGuess(ConfigKind.empty);
  if (text.contains('://') || _structured(text) != null) return _read(text);
  final plain = _fromBase64(text);
  final inner = plain == null
      ? const ConfigGuess(ConfigKind.unsupported)
      : _read(_trim(plain));
  // The core does not follow an address that is hidden in Base64.
  return inner.usable && inner.kind != ConfigKind.subscription
      ? inner
      : const ConfigGuess(ConfigKind.unsupported);
}

/// The address to fetch. Panels often put a title behind '#'.
String subscriptionAddress(String raw) => _trim(raw).split('#').first;

String _trim(String s) => (s.startsWith('\ufeff') ? s.substring(1) : s).trim();

Iterable<String> _lines(String text) => text
    .split('\n')
    .map((line) => line.trim())
    .where((line) => line.isNotEmpty && !line.startsWith('#'));

ConfigKind? _structured(String text) {
  if (text.startsWith('{')) return ConfigKind.json;
  final first = _lines(text).firstOrNull ?? '';
  return first == '---' || RegExp(r'^[^:]+:([ \t]|$)').hasMatch(first)
      ? ConfigKind.clash
      : null;
}

ConfigGuess _read(String text) {
  final structured = _structured(text);
  if (structured != null) return ConfigGuess(structured);
  final lines = _lines(text).toList();
  final protocols = <String>{};
  for (final line in lines) {
    final scheme = _scheme.firstMatch(line)?[1]?.toLowerCase() ?? '';
    final protocol = _protocols[scheme];
    if (protocol != null) {
      protocols.add(protocol);
    } else if (scheme == 'https' || scheme == 'http') {
      if (lines.length > 1) return const ConfigGuess(ConfigKind.mixed);
      return ConfigGuess(
        scheme == 'https' ? ConfigKind.subscription : ConfigKind.insecure,
      );
    } else {
      return ConfigGuess(ConfigKind.unsupported, scheme: scheme);
    }
  }
  return lines.isEmpty
      ? const ConfigGuess(ConfigKind.unsupported)
      : ConfigGuess(ConfigKind.link, protocols: protocols, count: lines.length);
}

/// Whole groups of four are enough to see what is inside, whatever the padding.
String? _fromBase64(String text) {
  final body = text
      .replaceAll(RegExp(r'\s'), '')
      .replaceAll(RegExp(r'=+$'), '')
      .replaceAll('-', '+')
      .replaceAll('_', '/');
  try {
    return utf8.decode(
      base64.decode(body.substring(0, body.length ~/ 4 * 4)),
      allowMalformed: true,
    );
  } on FormatException {
    return null;
  }
}
