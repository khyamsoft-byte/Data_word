
import 'package:flutter/services.dart';

/// A font the user added themselves («افزودن فونت», Amir 2027-01-01).
/// [name] comes from the file name and is used as the Flutter font
/// family, the DOCX font name and the PDF embed key, so a document
/// keeps referring to the same font everywhere.
class CustomFont {
  const CustomFont({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  int get sizeBytes => bytes.length;
}

/// Persian, user-facing validation failure for an added font file.
class CustomFontException implements Exception {
  const CustomFontException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract final class CustomFontRules {
  /// Logical cap per font file (web storage is base64 in localStorage).
  static const int maxBytes = 3 * 1024 * 1024;
  static const int maxFonts = 12;
  static const Set<String> reservedNames = {
    'lalezar',
    'vazirmatn',
    'vazirmatn-medium',
  };

  /// Display/family name from a picked file name: drops the extension
  /// and turns separators into spaces («IranSans-Bold.ttf» → «IranSans Bold»).
  static String nameFromFileName(String fileName) {
    var base = fileName.split(RegExp(r'[/\\]')).last;
    final dot = base.lastIndexOf('.');
    if (dot > 0) base = base.substring(0, dot);
    return base.replaceAll(RegExp(r'[_-]+'), ' ').trim();
  }

  static bool hasFontMagic(Uint8List bytes) {
    if (bytes.length < 4) return false;
    final tag = String.fromCharCodes(bytes.sublist(0, 4));
    return tag == 'OTTO' || // OpenType CFF
        tag == 'true' || // TrueType (Apple)
        tag == 'typ1' ||
        (bytes[0] == 0 && bytes[1] == 1 && bytes[2] == 0 && bytes[3] == 0);
  }

  /// Validates a picked file and returns its font name, or throws a
  /// [CustomFontException] with a clear Persian message.
  static String validate({
    required String fileName,
    required Uint8List bytes,
    required Iterable<String> existingNames,
  }) {
    final lower = fileName.toLowerCase();
    if (!lower.endsWith('.ttf') && !lower.endsWith('.otf')) {
      throw const CustomFontException(
        'فقط فایل فونت TTF یا OTF قابل افزودن است.',
      );
    }
    if (bytes.isEmpty) {
      throw const CustomFontException('فایل فونت خالی است.');
    }
    if (bytes.length > maxBytes) {
      throw const CustomFontException(
        'حجم فونت بیشتر از ۳ مگابایت است و قابل ذخیره نیست.',
      );
    }
    if (!hasFontMagic(bytes)) {
      throw const CustomFontException(
        'این فایل فونت معتبر نیست؛ یک فایل TTF یا OTF سالم انتخاب کنید.',
      );
    }
    final name = nameFromFileName(fileName);
    if (name.isEmpty) {
      throw const CustomFontException('نام فونت از نام فایل خوانده نشد.');
    }
    if (reservedNames.contains(name.toLowerCase())) {
      throw const CustomFontException(
        'این نام با فونت‌های داخلی اپ یکی است؛ نام فایل را عوض کنید.',
      );
    }
    if (existingNames.length >= maxFonts && !existingNames.contains(name)) {
      throw const CustomFontException(
        'حداکثر ۱۲ فونت اضافه می‌توانید داشته باشید؛ اول یکی را حذف کنید.',
      );
    }
    return name;
  }

  /// Registers the font bytes with Flutter so `fontFamily: name` renders.
  static Future<void> register(CustomFont font) async {
    final loader = FontLoader(font.name)
      ..addFont(
        Future.value(
          ByteData.view(
            font.bytes.buffer,
            font.bytes.offsetInBytes,
            font.bytes.lengthInBytes,
          ),
        ),
      );
    await loader.load();
  }
}
