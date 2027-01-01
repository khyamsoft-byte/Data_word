/// Persian spoken punctuation commands applied to dictated text.
/// Example: «سلام نقطه خط جدید چطوری علامت سؤال» -> «سلام.\nچطوری؟»
abstract final class VoiceCommands {
  static const _replacements = <String, String>{
    'پاراگراف جدید': '\n\n',
    'خط جدید': '\n',
    'سر خط': '\n',
    'علامت سؤال': '؟',
    'علامت سوال': '؟',
    'علامت تعجب': '!',
    'نقطه ویرگول': '؛',
    'دو نقطه': ':',
    'سه نقطه': '…',
    'ویرگول': '،',
    'کاما': '،',
    'نقطه': '.',
    'پرانتز باز': '(',
    'پرانتز بسته': ')',
    'گیومه باز': '«',
    'گیومه بسته': '»',
    'خط تیره': ' - ',
  };

  /// Applies commands when they appear as standalone spoken words.
  /// A command word inside a larger word is left untouched.
  static String apply(String input) {
    var text = ' $input ';
    // Longest phrases first so «نقطه ویرگول» wins over «نقطه».
    final keys = _replacements.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final key in keys) {
      text = text.replaceAll(' $key ', ' ${_replacements[key]} ');
      text = text.replaceAll(' $key\n', ' ${_replacements[key]}\n');
    }
    text = text.trim();
    // Tidy spacing around punctuation produced above.
    text = text
        .replaceAllMapped(RegExp(r'\s+([.،؛؟!:…»)])'), (m) => m.group(1)!)
        .replaceAllMapped(RegExp(r'([(«])\s+'), (m) => m.group(1)!)
        .replaceAll(RegExp(r'[ \t]+\n'), '\n')
        .replaceAll(RegExp(r'\n[ \t]+'), '\n')
        .replaceAll(RegExp(r' {2,}'), ' ');
    return text;
  }
}
