import 'package:flutter/material.dart';

/// Live dictation text aging («طیف آبی», Amir 2027-01-01): the newest
/// words are strong blue and older words gradually darken to the final
/// text color, word by word, so it reads like text being written live.
abstract final class LiveTextAging {
  /// Strong blue for the freshest word.
  static const Color freshBlue = Color(0xFF1D6FF2);

  /// Words over which blue fades into the final color.
  static const int gradientWords = 8;

  /// Splits [text] into words with an age factor per word:
  /// 0 = newest (blue), 1 = settled (final color).
  static List<({String word, double age})> ageWords(String text) {
    final words = text.trim().split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    return [
      for (var i = 0; i < words.length; i++)
        (
          word: words[i],
          age: ((words.length - 1 - i) / gradientWords).clamp(0.0, 1.0),
        ),
    ];
  }

  static Color colorFor(double age, Color finalColor) =>
      Color.lerp(freshBlue, finalColor, age.clamp(0.0, 1.0))!;
}

/// The current dictation turn's segment. Restart («ری‌استارت») clears
/// only this segment; text already in the document is never touched
/// because insertion happens once, at stop.
class DictationSegment {
  String _text = '';

  String get text => _text;
  bool get isEmpty => _text.isEmpty;

  void update(String partial) => _text = partial;

  /// Clears the current turn and returns what was discarded.
  String restart() {
    final discarded = _text;
    _text = '';
    return discarded;
  }
}
