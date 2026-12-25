import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:iranvpn/config_kind.dart';

void main() {
  const vless =
      'vless://aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee@192.0.2.1:443?security=tls#Test';
  const trojan = 'trojan://synthetic@192.0.2.1:443';
  const clash = 'proxies:\n  - name: synthetic\n    type: trojan\n';
  ConfigKind kind(String s) => guessConfig(s).kind;

  test('Every accepted link is recognised', () {
    for (final (link, protocol) in [
      (vless, 'VLESS'),
      (trojan, 'Trojan'),
      ('vmess://e30=', 'VMess'),
      ('ss://YTpi@192.0.2.1:443', 'Shadowsocks'),
      ('hy2://p@192.0.2.1:443', 'Hysteria2'),
      ('Hysteria2://p@192.0.2.1:443', 'Hysteria2'),
      ('tuic://a:b@192.0.2.1:443', 'TUIC'),
    ]) {
      final guess = guessConfig('  \ufeff$link\r\n'.trimLeft());
      expect(guess.kind, ConfigKind.link, reason: link);
      expect(guess.protocols, {protocol});
      expect(guess.count, 1);
    }
    final list = guessConfig('# title\n$vless\r\n\r\n$trojan\n$trojan');
    expect((list.kind, list.count), (ConfigKind.link, 3));
    expect(list.protocols, {'VLESS', 'Trojan'});
  });

  test('An HTTPS address is a subscription, alone', () {
    expect(kind(' https://example.invalid/sub?a=1 '), ConfigKind.subscription);
    expect(kind('HTTPS://example.invalid/sub'), ConfigKind.subscription);
    expect(
      subscriptionAddress(' https://example.invalid/sub#My%20panel\n'),
      'https://example.invalid/sub',
    );
    expect(kind('http://example.invalid/sub'), ConfigKind.insecure);
    expect(kind('https://example.invalid/a\n$vless'), ConfigKind.mixed);
    expect(kind('$vless\nhttps://example.invalid/a'), ConfigKind.mixed);
  });

  test('Files are recognised, also with links inside', () {
    expect(kind('{"outbounds":[]}'), ConfigKind.json);
    expect(kind('{"dns":"https://example.invalid"}'), ConfigKind.json);
    expect(kind(clash), ConfigKind.clash);
    expect(kind('---\n$clash'), ConfigKind.clash);
    expect(kind('port: 1\nurl: https://example.invalid'), ConfigKind.clash);
  });

  test('Base64 is opened in each of its forms', () {
    for (final text in ['$vless\n$trojan', '$vless\n$trojan\n', '$trojan ']) {
      final full = base64.encode(utf8.encode(text));
      final bare = full.replaceAll('=', '');
      for (final form in [
        full,
        bare,
        base64Url.encode(utf8.encode(text)),
        '${bare.substring(0, 20)}\n${bare.substring(20)}',
      ]) {
        expect(kind(form), ConfigKind.link, reason: form);
      }
    }
    expect(kind(base64.encode(utf8.encode(clash))), ConfigKind.clash);
    expect(
      kind(base64.encode(utf8.encode('https://example.invalid/a'))),
      ConfigKind.unsupported,
    );
  });

  test('The rest is refused and its type is named', () {
    expect(kind(' \n'), ConfigKind.empty);
    for (final text in ['hello', 'سلام', '[1]', 'example.com:443', '#', 'ab']) {
      expect(kind(text), ConfigKind.unsupported, reason: text);
    }
    final guess = guessConfig('$vless\nssr://abc');
    expect((guess.kind, guess.scheme), (ConfigKind.unsupported, 'ssr'));
    expect(guess.usable, isFalse);
  });
}
