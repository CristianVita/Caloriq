/// Query normalisation shared by local and online food search.
abstract final class SearchText {
  // Dart has no Unicode decomposition, so the accented Latin letters are listed.
  static const _accented =
      'àáâãäåçèéêëìíîïñòóôõöùúûüýÿāăąćĉċčďēĕėęěĝğġģĥĩīĭįĵķĺļľńņňōŏőŕŗřśŝşšţťũūŭůűųŵŷźżž'
      'ơưǎǐǒǔǖǘǚǜǟǡǧǩǫǭǰǵǹǻȁȃȅȇȉȋȍȏȑȓȕȗșțȟȧȩȫȭȯȱȳḁḃḅḇḉḋḍḏḑḓḕḗḙḛḝḟḡḣḥḧḩḫḭḯḱḳḵḷḹḻḽḿṁṃṅṇṉṋ'
      'ṍṏṑṓṕṗṙṛṝṟṡṣṥṧṩṫṭṯṱṳṵṷṹṻṽṿẁẃẅẇẉẋẍẏẑẓẕẖẗẘẙạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừử'
      'ữựỳỵỷỹ';
  static const _plain =
      'aaaaaaceeeeiiiinooooouuuuyyaaaccccdeeeeegggghiiiijklllnnnooorrrssssttuuuuuuwyzzz'
      'ouaiouuuuuaagkoojgnaaaeeiioorruusthaeooooyabbbcdddddeeeeefghhhhhiikkkllllmmmnnnn'
      'oooopprrrrsssssttttuuuuuvvwwwwwxxyzzzhtwyaaaaaaaaaaaaeeeeeeeeiioooooooooooouuuuu'
      'uuyyyy';
  static final _plainOf = {for (var i = 0; i < _accented.length; i++) _accented[i]: _plain[i]};
  static final _marks = RegExp(r'\p{M}+', unicode: true);
  static final _separators = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

  /// Lower-case, without diacritics (ă â î ș ț -> a a i s t) and without
  /// punctuation, so "Brânză" and "branza" match and no search-syntax
  /// characters reach the server.
  static String normalize(String text) {
    final lower = text.toLowerCase().replaceAll(_marks, '');
    final plain = String.fromCharCodes([
      for (final rune in lower.runes) _plainOf[String.fromCharCode(rune)]?.codeUnitAt(0) ?? rune,
    ]);
    return plain.replaceAll(_separators, ' ').trim();
  }

  static List<String> tokens(String text) => normalize(text).split(' ').where((t) => t.isNotEmpty).toList();

  /// EAN-8, UPC-A, EAN-13 and GTIN-14 are 8 to 14 digits.
  static bool isBarcode(String text) => RegExp(r'^[0-9]{8,14}$').hasMatch(text.trim());
}
