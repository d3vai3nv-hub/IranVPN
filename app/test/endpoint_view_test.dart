import 'package:flutter_test/flutter_test.dart';
import 'package:iranvpn/endpoint_view.dart';

void main() {
  final source = [
    {
      'id': 'a',
      'name': 'Zulu \u{1f1fa}\u{1f1f8}',
      'label': 1,
      'protocol': 'trojan',
    },
    {
      'id': 'b',
      'name': 'Alpha \u{1f1e9}\u{1f1ea}',
      'label': 2,
      'protocol': 'vmess',
    },
    {'id': 'c', 'name': 'No flag', 'label': 3, 'protocol': 'ssh'},
    {
      'id': 'd',
      'name': 'Zulu \u{1f1fa}\u{1f1f8}',
      'label': 4,
      'protocol': 'trojan',
    },
  ];
  test('Proxy sort is stable, does not mutate the profile, and puts unknown delay last', () {
    final orders = {
      'original': ['a', 'b', 'c', 'd'],
      'name': ['b', 'c', 'a', 'd'],
      'country': ['b', 'a', 'd', 'c'],
      'delay': ['a', 'd', 'b', 'c'],
      'protocol': ['c', 'a', 'd', 'b'],
      'selected': ['d', 'a', 'b', 'c'],
    };
    for (final entry in orders.entries) {
      final rows = EndpointView.rows(
        source,
        sort: entry.key,
        query: '',
        fallback: 'servers',
        delays: {'a': 5, 'b': 10, 'c': -1, 'd': 5},
        selected: 'd',
      );
      expect(rows.map((e) => e['id']).toList(), entry.value);
    }
    expect(source.map((e) => e['id']).toList(), ['a', 'b', 'c', 'd']);
  });
  test('Proxy search uses safe labels, protocol and imported flags without geolocation', () {
    List<String> find(String query) => EndpointView.rows(
      source,
      sort: 'original',
      query: query,
      fallback: 'servers',
    ).map((e) => e['id'] as String).toList();
    expect(find('VMESS'), ['b']);
    expect(find('zulu'), ['a', 'd']);
    expect(find('\u{1f1fa}\u{1f1f8}'), ['a', 'd']);
    expect(find('missing'), isEmpty);
    expect(EndpointView.flag({'name': 'normal name'}), '');
    expect(EndpointView.title({'label': 2}, 'servers'), 'servers 2');
  });
}
