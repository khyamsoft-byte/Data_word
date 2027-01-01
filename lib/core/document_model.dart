import 'dart:convert';

enum PageSizeKind { a4, a5, letter }

extension PageSizeKindX on PageSizeKind {
  String get label => switch (this) {
    PageSizeKind.a4 => 'A4',
    PageSizeKind.a5 => 'A5',
    PageSizeKind.letter => 'Letter',
  };

  /// Portrait size in centimetres (width, height).
  (double, double) get sizeCm => switch (this) {
    PageSizeKind.a4 => (21.0, 29.7),
    PageSizeKind.a5 => (14.8, 21.0),
    PageSizeKind.letter => (21.59, 27.94),
  };
}

class PageSetup {
  const PageSetup({
    this.size = PageSizeKind.a4,
    this.landscape = false,
    this.marginCm = 2.0,
    this.headerText = '',
    this.footerText = '',
    this.showPageNumber = true,
  });

  final PageSizeKind size;
  final bool landscape;
  final double marginCm;
  final String headerText;
  final String footerText;
  final bool showPageNumber;

  (double, double) get pageCm {
    final (w, h) = size.sizeCm;
    return landscape ? (h, w) : (w, h);
  }

  PageSetup copyWith({
    PageSizeKind? size,
    bool? landscape,
    double? marginCm,
    String? headerText,
    String? footerText,
    bool? showPageNumber,
  }) => PageSetup(
    size: size ?? this.size,
    landscape: landscape ?? this.landscape,
    marginCm: marginCm ?? this.marginCm,
    headerText: headerText ?? this.headerText,
    footerText: footerText ?? this.footerText,
    showPageNumber: showPageNumber ?? this.showPageNumber,
  );

  Map<String, dynamic> toJson() => {
    'size': size.name,
    'landscape': landscape,
    'marginCm': marginCm,
    'headerText': headerText,
    'footerText': footerText,
    'showPageNumber': showPageNumber,
  };

  factory PageSetup.fromJson(Map<String, dynamic> j) => PageSetup(
    size: PageSizeKind.values.firstWhere(
      (e) => e.name == j['size'],
      orElse: () => PageSizeKind.a4,
    ),
    landscape: j['landscape'] == true,
    marginCm: (j['marginCm'] as num?)?.toDouble() ?? 2.0,
    headerText: j['headerText'] as String? ?? '',
    footerText: j['footerText'] as String? ?? '',
    showPageNumber: j['showPageNumber'] != false,
  );
}

class TextRun {
  const TextRun(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.colorHex,
    this.highlightHex,
    this.fontSize,
    this.fontFamily,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final String? colorHex;
  final String? highlightHex;
  final double? fontSize;
  final String? fontFamily;

  Map<String, dynamic> toJson() => {
    't': text,
    if (bold) 'b': true,
    if (italic) 'i': true,
    if (underline) 'u': true,
    if (colorHex != null) 'c': colorHex,
    if (highlightHex != null) 'h': highlightHex,
    if (fontSize != null) 's': fontSize,
    if (fontFamily != null) 'f': fontFamily,
  };

  factory TextRun.fromJson(Map<String, dynamic> j) => TextRun(
    j['t'] as String? ?? '',
    bold: j['b'] == true,
    italic: j['i'] == true,
    underline: j['u'] == true,
    colorHex: j['c'] as String?,
    highlightHex: j['h'] as String?,
    fontSize: (j['s'] as num?)?.toDouble(),
    fontFamily: j['f'] as String?,
  );
}

enum BlockKind {
  paragraph,
  heading1,
  heading2,
  heading3,
  quote,
  bullet,
  numbered,
}

enum BlockAlign { right, left, center, justify }

class DocBlock {
  const DocBlock({
    this.kind = BlockKind.paragraph,
    this.align = BlockAlign.right,
    this.runs = const [],
    this.lineHeight = 1.5,
  });

  final BlockKind kind;
  final BlockAlign align;
  final List<TextRun> runs;
  final double lineHeight;

  String get plainText => runs.map((r) => r.text).join();

  DocBlock copyWith({
    BlockKind? kind,
    BlockAlign? align,
    List<TextRun>? runs,
    double? lineHeight,
  }) => DocBlock(
    kind: kind ?? this.kind,
    align: align ?? this.align,
    runs: runs ?? this.runs,
    lineHeight: lineHeight ?? this.lineHeight,
  );

  Map<String, dynamic> toJson() => {
    'k': kind.name,
    'a': align.name,
    'lh': lineHeight,
    'r': runs.map((r) => r.toJson()).toList(),
  };

  factory DocBlock.fromJson(Map<String, dynamic> j) => DocBlock(
    kind: BlockKind.values.firstWhere(
      (e) => e.name == j['k'],
      orElse: () => BlockKind.paragraph,
    ),
    align: BlockAlign.values.firstWhere(
      (e) => e.name == j['a'],
      orElse: () => BlockAlign.right,
    ),
    lineHeight: (j['lh'] as num?)?.toDouble() ?? 1.5,
    runs: ((j['r'] as List?) ?? const [])
        .map((e) => TextRun.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );
}

/// The working document. The user's original .docx file is never modified;
/// imports are converted into this model and stored as a separate copy.
class WordDocumentModel {
  WordDocumentModel({
    required this.id,
    required this.title,
    required this.blocks,
    this.page = const PageSetup(),
    required this.createdAt,
    required this.updatedAt,
    this.sourceFileName,
  });

  final String id;
  String title;
  List<DocBlock> blocks;
  PageSetup page;
  final DateTime createdAt;
  DateTime updatedAt;
  final String? sourceFileName;

  String get plainText => blocks.map((b) => b.plainText).join('\n');

  int get wordCount => plainText.trim().isEmpty
      ? 0
      : plainText.trim().split(RegExp(r'\s+')).length;

  /// Rough page estimate from characters per page at the current setup.
  int get estimatedPages {
    final (w, h) = page.pageCm;
    final usableW = w - page.marginCm * 2;
    final usableH = h - page.marginCm * 2;
    final charsPerLine = (usableW / 0.42).clamp(20, 120);
    final linesPerPage = (usableH / 0.75).clamp(10, 80);
    var lines = 0.0;
    for (final b in blocks) {
      lines += (b.plainText.length / charsPerLine).ceil().clamp(1, 10000);
    }
    return (lines / linesPerPage).ceil().clamp(1, 100000);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'page': page.toJson(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'sourceFileName': sourceFileName,
    'blocks': blocks.map((b) => b.toJson()).toList(),
  };

  factory WordDocumentModel.fromJson(
    Map<String, dynamic> j,
  ) => WordDocumentModel(
    id: j['id'] as String,
    title: j['title'] as String? ?? 'سند بدون عنوان',
    page: PageSetup.fromJson(
      Map<String, dynamic>.from((j['page'] as Map?) ?? const {}),
    ),
    createdAt:
        DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
    updatedAt:
        DateTime.tryParse(j['updatedAt'] as String? ?? '') ?? DateTime.now(),
    sourceFileName: j['sourceFileName'] as String?,
    blocks: ((j['blocks'] as List?) ?? const [])
        .map((e) => DocBlock.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );

  String encode() => jsonEncode(toJson());

  static WordDocumentModel decode(String s) =>
      WordDocumentModel.fromJson(jsonDecode(s) as Map<String, dynamic>);

  static WordDocumentModel blank({String title = 'سند جدید'}) {
    final now = DateTime.now();
    return WordDocumentModel(
      id: now.microsecondsSinceEpoch.toString(),
      title: title,
      blocks: const [DocBlock()],
      createdAt: now,
      updatedAt: now,
    );
  }
}
