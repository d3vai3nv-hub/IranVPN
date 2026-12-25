class EndpointView {
  static String title(Map<String, dynamic> endpoint, String fallback) {
    final name = endpoint['name'];
    return name is String && name.trim().isNotEmpty
        ? name
        : '$fallback ${endpoint['label']}';
  }

  // The flag is provider metadata, never a geolocation result.
  static String flag(Map<String, dynamic> endpoint) {
    final name = endpoint['name'];
    if (name is! String) return '';
    int? previous;
    for (final rune in name.runes) {
      if (rune >= 0x1f1e6 && rune <= 0x1f1ff) {
        if (previous != null) return String.fromCharCodes([previous, rune]);
        previous = rune;
      } else {
        previous = null;
      }
    }
    return '';
  }

  static List<Map<String, dynamic>> rows(
    List<dynamic> endpoints, {
    required String sort,
    required String query,
    required String fallback,
    Map<dynamic, dynamic> delays = const {},
    String? selected,
  }) {
    final text = query.trim().toLowerCase();
    final indexed = [
      for (var i = 0; i < endpoints.length; i++)
        (index: i, value: Map<String, dynamic>.from(endpoints[i] as Map)),
    ];
    final shown = indexed
        .where(
          (row) =>
              text.isEmpty ||
              '${title(row.value, fallback)} ${row.value['protocol']} ${flag(row.value)}'
                  .toLowerCase()
                  .contains(text),
        )
        .toList();
    int compareMissingLast(String a, String b) {
      if (a.isEmpty != b.isEmpty) return a.isEmpty ? 1 : -1;
      return a.compareTo(b);
    }

    double delay(Map<String, dynamic> row) {
      final value = delays[row['id']];
      return value is num && value.isFinite && value >= 0
          ? value.toDouble()
          : double.infinity;
    }

    shown.sort((a, b) {
      final result = switch (sort) {
        'name' => title(
          a.value,
          fallback,
        ).toLowerCase().compareTo(title(b.value, fallback).toLowerCase()),
        'country' => compareMissingLast(flag(a.value), flag(b.value)),
        'protocol' => '${a.value['protocol']}'.compareTo(
          '${b.value['protocol']}',
        ),
        'delay' => delay(a.value).compareTo(delay(b.value)),
        'selected' => (a.value['id'] == selected ? 0 : 1).compareTo(
          b.value['id'] == selected ? 0 : 1,
        ),
        _ => 0,
      };
      return result == 0 ? a.index.compareTo(b.index) : result;
    });
    return [for (final row in shown) row.value];
  }
}
