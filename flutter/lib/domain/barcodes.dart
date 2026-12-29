/// EAN-13, EAN-8, UPC-A and UPC-E product codes.
abstract final class Barcodes {
  /// The form used for lookups and storage, or null when [raw] is not a valid
  /// product code (wrong length or check digit), e.g. a misread.
  ///
  /// UPC-A and UPC-E become their 13-digit EAN form, as Open Food Facts stores
  /// them; EAN-8 stays as it is. [isUpcE] is needed because a UPC-E code has
  /// 8 digits like an EAN-8.
  static String? canonical(String raw, {bool isUpcE = false}) {
    if (!RegExp(r'^[0-9]+$').hasMatch(raw)) return null;
    final code = isUpcE ? _expandUpcE(raw) : raw;
    if (code == null) return null;
    if (code.length != 8 && code.length != 12 && code.length != 13) return null;
    if (!_hasValidCheckDigit(code)) return null;
    return code.length == 12 ? '0$code' : code;
  }

  /// Every way [barcode] may have been stored.
  static List<String> variants(String barcode) {
    if (barcode.length == 13 && barcode.startsWith('0')) return [barcode, barcode.substring(1)];
    if (barcode.length == 12) return [barcode, '0$barcode'];
    return [barcode];
  }

  /// UPC-E (number system, six digits, check digit) is a zero-suppressed UPC-A.
  static String? _expandUpcE(String code) {
    if (code.length != 8 || (code[0] != '0' && code[0] != '1')) return null;
    final d = code.substring(1, 7);
    final last = d[5];
    final body = switch (last) {
      '0' || '1' || '2' => '${d.substring(0, 2)}${last}0000${d.substring(2, 5)}',
      '3' => '${d.substring(0, 3)}00000${d.substring(3, 5)}',
      '4' => '${d.substring(0, 4)}00000${d[4]}',
      _ => '${d.substring(0, 5)}0000$last',
    };
    return '${code[0]}$body${code[7]}';
  }

  /// GS1 rule: digits left of the check digit weigh 3, 1, 3, 1… from the right.
  static bool _hasValidCheckDigit(String code) {
    var sum = 0;
    for (var i = code.length - 2, weight = 3; i >= 0; i--, weight = 4 - weight) {
      sum += int.parse(code[i]) * weight;
    }
    return (10 - sum % 10) % 10 == int.parse(code[code.length - 1]);
  }
}
