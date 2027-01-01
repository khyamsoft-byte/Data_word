import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/persian.dart';
import '../fonts/custom_fonts.dart';
import '../fonts/custom_fonts_cubit.dart';
import 'soft_ui.dart';

const _fontSizes = [11, 12, 13, 14, 16, 18, 20, 24, 28];
const _lineHeights = [1.0, 1.15, 1.5, 2.0];
const _textColors = [
  '#1A1A1A',
  '#064E3B',
  '#C9A227',
  '#B3261E',
  '#1D4ED8',
  '#6D28D9',
  '#666666',
];
const _highlightColors = [
  '#FFF3B0',
  '#D3F9D8',
  '#D0EBFF',
  '#FFE3E3',
  '#E5DBFF',
  '#F7F1E3',
];

Color _hexColor(String hex) =>
    Color(int.parse('FF${hex.substring(1)}', radix: 16));

/// Soft floating formatting bar (reference style): opaque white/gray pill,
/// circular soft buttons. Kept for API compatibility; the editor's mini-bar
/// uses the same visual language.
class FormatToolbar extends StatelessWidget {
  const FormatToolbar({super.key, required this.controller});

  final QuillController controller;

  bool _active(String key) =>
      controller.getSelectionStyle().attributes.containsKey(key);

  void _toggle(Attribute<dynamic> attribute, String key) {
    controller.formatSelection(
      _active(key) ? Attribute.clone(attribute, null) : attribute,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final style = controller.getSelectionStyle().attributes;
        return Container(
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.border),
            boxShadow: [
              BoxShadow(
                color: p.shadow,
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _BarButton(
                  icon: HugeIcons.strokeRoundedUndo,
                  tooltip: 'واگرد',
                  enabled: controller.hasUndo,
                  onTap: controller.undo,
                ),
                _BarButton(
                  icon: HugeIcons.strokeRoundedRedo,
                  tooltip: 'از نو',
                  enabled: controller.hasRedo,
                  onTap: controller.redo,
                ),
                _BarButton(
                  icon: HugeIcons.strokeRoundedTextBold,
                  tooltip: 'پررنگ',
                  active: _active(Attribute.bold.key),
                  onTap: () => _toggle(Attribute.bold, Attribute.bold.key),
                ),
                _BarButton(
                  icon: HugeIcons.strokeRoundedTextItalic,
                  tooltip: 'کج',
                  active: _active(Attribute.italic.key),
                  onTap: () => _toggle(Attribute.italic, Attribute.italic.key),
                ),
                _BarButton(
                  icon: HugeIcons.strokeRoundedTextUnderline,
                  tooltip: 'زیرخط',
                  active: _active(Attribute.underline.key),
                  onTap: () =>
                      _toggle(Attribute.underline, Attribute.underline.key),
                ),
                _BarButton(
                  icon: HugeIcons.strokeRoundedRightToLeftListBullet,
                  tooltip: 'فهرست نشانه‌دار',
                  active: style[Attribute.list.key]?.value == 'bullet',
                  onTap: () => _toggle(Attribute.ul, Attribute.list.key),
                ),
                _BarButton(
                  icon: HugeIcons.strokeRoundedRightToLeftListNumber,
                  tooltip: 'فهرست شماره‌دار',
                  active: style[Attribute.list.key]?.value == 'ordered',
                  onTap: () => _toggle(Attribute.ol, Attribute.list.key),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.enabled = true,
  });

  final List<List<dynamic>> icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? p.controlActive : p.control,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(
              child: HugeIcon(
                icon: icon,
                size: 21,
                color: !enabled
                    ? p.muted.withValues(alpha: 0.45)
                    : active
                    ? p.accent
                    : p.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «قالب‌بندی بیشتر» panel in the soft reference style: live preview card,
/// «Aa» font-weight cards, typography rows, alignment cards, paragraph
/// styles, colour dots and circular tools with labels. Every previous
/// formatting tool is here and wired to the same Quill attributes.
class FormatPanel extends StatelessWidget {
  const FormatPanel({super.key, required this.controller});

  final QuillController controller;

  Map<String, Attribute<dynamic>> get _style =>
      controller.getSelectionStyle().attributes;

  bool _active(String key) => _style.containsKey(key);

  void _toggle(Attribute<dynamic> attribute, String key) {
    controller.formatSelection(
      _active(key) ? Attribute.clone(attribute, null) : attribute,
    );
  }

  void _set(Attribute<dynamic> attribute, Object? value) =>
      controller.formatSelection(Attribute.clone(attribute, value));

  double get _fontSize {
    final v = _style[Attribute.size.key]?.value;
    if (v is num) return v.toDouble();
    return double.tryParse('$v') ?? 14;
  }

  double get _lineHeight {
    final v = _style[Attribute.lineHeight.key]?.value;
    return v is num ? v.toDouble() : 1.5;
  }

  String get _align => '${_style[Attribute.align.key]?.value ?? 'right'}';

  int? get _header {
    final v = _style[Attribute.header.key]?.value;
    return v is num ? v.toInt() : null;
  }

  bool get _isQuote => _active(Attribute.blockQuote.key);

  /// 0 = لاله‌زار (پیش‌فرض)، 1 = وزیرمتن متوسط، 2 = ضخیم مصنوعی لاله‌زار.
  int get _weight {
    if (_active(Attribute.bold.key)) return 2;
    if (_style[Attribute.font.key]?.value == 'Vazirmatn-Medium') return 1;
    return 0;
  }

  void _setWeight(int weight) {
    // Lalezar is the default document font and has only a Regular weight,
    // so «ضخیم» is synthesized bold on Lalezar. Vazirmatn Medium stays as
    // an explicit alternative.
    _set(Attribute.font, weight == 1 ? 'Vazirmatn-Medium' : 'Lalezar');
    _set(Attribute.bold, weight == 2 ? true : null);
  }

  /// A user-added font («افزودن فونت») currently applied, if any.
  String? get _customFont {
    final family = _style[Attribute.font.key]?.value as String?;
    if (family == null || family == 'Lalezar' || family == 'Vazirmatn-Medium') {
      return null;
    }
    return family;
  }

  void _setCustomFont(String name) => _set(Attribute.font, name);

  Future<void> _addFont(BuildContext context) async {
    final cubit = context.read<CustomFontsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['ttf', 'otf'],
    );
    if (files.isEmpty) return;
    final file = files.first;
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('فایل فونت خوانده نشد؛ دوباره تلاش کنید.'),
        ),
      );
      return;
    }
    try {
      final name = await cubit.addFont(fileName: file.name, bytes: bytes);
      _setCustomFont(name);
      messenger.showSnackBar(
        SnackBar(content: Text('فونت «$name» اضافه و اعمال شد.')),
      );
    } on CustomFontException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('افزودن فونت ناموفق بود؛ دوباره تلاش کنید.'),
        ),
      );
    }
  }

  String get _previewText {
    final sel = controller.selection;
    if (sel.isValid && !sel.isCollapsed) {
      final text = controller.document
          .getPlainText(sel.start, sel.end - sel.start)
          .trim();
      if (text.isNotEmpty) return text;
    }
    return 'صحبت کنید، متن آماده تحویل بگیرید؛ سند شما همین‌جا شکل می‌گیرد.';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final p = SoftPalette.of(context);
        final sizeIndex = _fontSizes.indexWhere((s) => s >= _fontSize);
        final lhIndex = _lineHeights.indexWhere((h) => h >= _lineHeight);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ---- Live preview card ----
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'پیش‌نمایش',
                    style: TextStyle(
                      fontFamily: 'Lalezar',
                      fontSize: 11.5,
                      color: p.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _previewText,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: switch (_align) {
                      'center' => TextAlign.center,
                      'left' => TextAlign.left,
                      'justify' => TextAlign.justify,
                      _ => TextAlign.right,
                    },
                    style: TextStyle(
                      fontFamily:
                          _customFont ??
                          (_weight == 1 ? 'Vazirmatn-Medium' : 'Lalezar'),
                      fontSize: _fontSize.clamp(12, 26),
                      height: _lineHeight,
                      fontWeight: _weight == 2
                          ? FontWeight.w700
                          : _weight == 1
                          ? FontWeight.w500
                          : FontWeight.w400,
                      fontStyle: _active(Attribute.italic.key)
                          ? FontStyle.italic
                          : FontStyle.normal,
                      decoration: _active(Attribute.underline.key)
                          ? TextDecoration.underline
                          : null,
                      color: _style[Attribute.color.key]?.value is String
                          ? _hexColor(
                              _style[Attribute.color.key]!.value as String,
                            )
                          : p.text,
                      backgroundColor:
                          _style[Attribute.background.key]?.value is String
                          ? _hexColor(
                              _style[Attribute.background.key]!.value as String,
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // ---- Font weight «Aa» cards ----
            const SoftLabel('انتخاب قلم'),
            Row(
              children: [
                for (final (weight, label, w) in const [
                  (0, 'لاله‌زار', FontWeight.w400),
                  (1, 'وزیرمتن متوسط', FontWeight.w500),
                  (2, 'ضخیم', FontWeight.w700),
                ]) ...[
                  Expanded(
                    child: SelectableCard(
                      selected: _customFont == null && _weight == weight,
                      onTap: () => _setWeight(weight),
                      child: Column(
                        children: [
                          Text(
                            'آا',
                            style: TextStyle(
                              fontFamily: weight == 1
                                  ? 'Vazirmatn-Medium'
                                  : 'Lalezar',
                              fontSize: 24,
                              fontWeight: w,
                              color: p.text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            style: TextStyle(
                              fontFamily: 'Lalezar',
                              fontSize: 11.5,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (weight != 2) const SizedBox(width: 10),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'لاله‌زار فونت پیش‌فرض سند است و فقط وزن معمولی دارد؛ «ضخیم» به‌صورت مصنوعی ساخته می‌شود.',
              style: TextStyle(
                fontFamily: 'Lalezar',
                fontSize: 11.5,
                color: p.muted,
              ),
            ),
            const SizedBox(height: 12),
            BlocBuilder<CustomFontsCubit, CustomFontsState>(
              builder: (context, fontsState) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final font in fontsState.fonts) ...[
                    _CustomFontRow(
                      font: font,
                      selected: _customFont == font.name,
                      onTap: () => _setCustomFont(font.name),
                      onDelete: () async {
                        await context.read<CustomFontsCubit>().removeFont(
                          font.name,
                        );
                        if (_customFont == font.name) _setWeight(0);
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                  OutlinedButton.icon(
                    onPressed: () => _addFont(context),
                    icon: const HugeIcon(
                      icon: HugeIcons.strokeRoundedAdd01,
                      size: 18,
                    ),
                    label: const Text(
                      'افزودن فونت',
                      style: TextStyle(
                        fontFamily: 'Lalezar',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'فایل TTF یا OTF از گوشی انتخاب کنید؛ فونت در اپ ذخیره '
                    'می‌شود و در خروجی Word و PDF هم می‌آید.',
                    style: TextStyle(
                      fontFamily: 'Lalezar',
                      fontSize: 11.5,
                      color: p.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // ---- Typography rows ----
            const SoftLabel('تایپوگرافی'),
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: [
                  _TypeRow(
                    icon: HugeIcons.strokeRoundedTextFont,
                    title: 'اندازه قلم',
                    trailing: StepperCapsule(
                      valueLabel: Fa.digits(_fontSize.round()),
                      onMinus: sizeIndex <= 0
                          ? null
                          : () =>
                                _set(Attribute.size, _fontSizes[sizeIndex - 1]),
                      onPlus: sizeIndex >= _fontSizes.length - 1
                          ? null
                          : () =>
                                _set(Attribute.size, _fontSizes[sizeIndex + 1]),
                    ),
                  ),
                  Divider(height: 1, color: p.border),
                  _TypeRow(
                    icon: HugeIcons.strokeRoundedTextBold,
                    title: 'وزن قلم',
                    subtitle: switch (_weight) {
                      2 => '۷۰۰',
                      1 => '۵۰۰',
                      _ => '۴۰۰',
                    },
                    trailing: SizedBox(
                      width: 216,
                      child: CapsuleSegmented<int>(
                        options: const [
                          (0, 'معمولی'),
                          (1, 'متوسط'),
                          (2, 'ضخیم'),
                        ],
                        selected: _weight,
                        onChanged: _setWeight,
                      ),
                    ),
                  ),
                  Divider(height: 1, color: p.border),
                  _TypeRow(
                    icon: HugeIcons.strokeRoundedTextIndent01,
                    title: 'فاصله خط‌ها',
                    trailing: StepperCapsule(
                      valueLabel: Fa.digits(
                        _lineHeight.toString().replaceAll('.', '٫'),
                      ),
                      onMinus: lhIndex <= 0
                          ? null
                          : () => _set(
                              Attribute.lineHeight,
                              _lineHeights[lhIndex - 1],
                            ),
                      onPlus: lhIndex >= _lineHeights.length - 1
                          ? null
                          : () => _set(
                              Attribute.lineHeight,
                              _lineHeights[lhIndex + 1],
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // ---- Paragraph style cards ----
            const SoftLabel('سبک پاراگراف'),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (label, level, size) in const [
                    ('متن', null, 15.0),
                    ('عنوان ۱', 1, 24.0),
                    ('عنوان ۲', 2, 20.0),
                    ('عنوان ۳', 3, 17.0),
                  ]) ...[
                    SelectableCard(
                      width: 86,
                      selected: !_isQuote && _header == level,
                      onTap: () => _set(Attribute.header, level),
                      child: Column(
                        children: [
                          Text(
                            'آ',
                            style: TextStyle(
                              fontFamily: 'Lalezar',
                              fontSize: size,
                              fontWeight: level == null
                                  ? FontWeight.w400
                                  : FontWeight.w800,
                              color: level == null ? p.text : p.accent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            style: TextStyle(
                              fontFamily: 'Lalezar',
                              fontSize: 11.5,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  SelectableCard(
                    width: 86,
                    selected: _isQuote,
                    onTap: () =>
                        _toggle(Attribute.blockQuote, Attribute.blockQuote.key),
                    child: Column(
                      children: [
                        HugeIcon(
                          icon: HugeIcons.strokeRoundedRightToLeftBlockQuote,
                          size: 24,
                          color: p.accent,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'نقل‌قول',
                          style: TextStyle(
                            fontFamily: 'Lalezar',
                            fontSize: 11.5,
                            color: p.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // ---- Alignment cards ----
            const SoftLabel('تراز متن'),
            Row(
              children: [
                for (final (value, label, icon) in const [
                  ('right', 'راست', HugeIcons.strokeRoundedTextAlignRight),
                  ('center', 'وسط', HugeIcons.strokeRoundedTextAlignCenter),
                  ('left', 'چپ', HugeIcons.strokeRoundedTextAlignLeft),
                  (
                    'justify',
                    'دوطرفه',
                    HugeIcons.strokeRoundedTextAlignJustify,
                  ),
                ]) ...[
                  Expanded(
                    child: SelectableCard(
                      selected: _align == value,
                      onTap: () => _set(Attribute.align, value),
                      child: Column(
                        children: [
                          HugeIcon(icon: icon, size: 23, color: p.text),
                          const SizedBox(height: 5),
                          Text(
                            label,
                            style: TextStyle(
                              fontFamily: 'Lalezar',
                              fontSize: 11.5,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (value != 'justify') const SizedBox(width: 10),
                ],
              ],
            ),
            const SizedBox(height: 18),

            // ---- Colours ----
            const SoftLabel('رنگ متن'),
            _ColorDots(
              colors: _textColors,
              selected: _style[Attribute.color.key]?.value as String?,
              onPicked: (hex) => _set(Attribute.color, hex),
            ),
            const SizedBox(height: 14),
            const SoftLabel('هایلایت'),
            _ColorDots(
              colors: _highlightColors,
              selected: _style[Attribute.background.key]?.value as String?,
              onPicked: (hex) => _set(Attribute.background, hex),
            ),
            const SizedBox(height: 20),

            // ---- Circular tools with labels ----
            const SoftLabel('ابزارها'),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CircleControl(
                  icon: HugeIcons.strokeRoundedTextItalic,
                  label: 'کج',
                  active: _active(Attribute.italic.key),
                  onTap: () => _toggle(Attribute.italic, Attribute.italic.key),
                ),
                CircleControl(
                  icon: HugeIcons.strokeRoundedTextUnderline,
                  label: 'زیرخط',
                  active: _active(Attribute.underline.key),
                  onTap: () =>
                      _toggle(Attribute.underline, Attribute.underline.key),
                ),
                CircleControl(
                  icon: HugeIcons.strokeRoundedRightToLeftListBullet,
                  label: 'نشانه‌دار',
                  active: _style[Attribute.list.key]?.value == 'bullet',
                  onTap: () => _toggle(Attribute.ul, Attribute.list.key),
                ),
                CircleControl(
                  icon: HugeIcons.strokeRoundedRightToLeftListNumber,
                  label: 'شماره‌دار',
                  active: _style[Attribute.list.key]?.value == 'ordered',
                  onTap: () => _toggle(Attribute.ol, Attribute.list.key),
                ),
                CircleControl(
                  icon: HugeIcons.strokeRoundedUndo,
                  label: 'واگرد',
                  enabled: controller.hasUndo,
                  onTap: controller.undo,
                ),
                CircleControl(
                  icon: HugeIcons.strokeRoundedRedo,
                  label: 'از نو',
                  enabled: controller.hasRedo,
                  onTap: controller.redo,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'تنها خانواده قلم موجود در اپ وزیرمتن است؛ کارت‌ها وزن‌های واقعی آن‌اند.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Lalezar',
                fontSize: 11,
                color: p.muted.withValues(alpha: 0.8),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TypeRow extends StatelessWidget {
  const _TypeRow({
    required this.icon,
    required this.title,
    required this.trailing,
    this.subtitle,
  });

  final List<List<dynamic>> icon;
  final String title;
  final String? subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          HugeIcon(icon: icon, size: 20, color: p.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Lalezar',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontFamily: 'Lalezar',
                      fontSize: 11.5,
                      color: p.muted,
                    ),
                  ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

class _ColorDots extends StatelessWidget {
  const _ColorDots({
    required this.colors,
    required this.selected,
    required this.onPicked,
  });

  final List<String> colors;
  final String? selected;
  final ValueChanged<String?> onPicked;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        ColorDot(
          color: p.card,
          none: true,
          selected: selected == null,
          onTap: () => onPicked(null),
        ),
        for (final hex in colors)
          ColorDot(
            color: _hexColor(hex),
            selected: selected?.toUpperCase() == hex.toUpperCase(),
            onTap: () => onPicked(hex),
          ),
      ],
    );
  }
}

/// One user-added font in the font panel: tap applies it to the
/// selection/document, the trash button deletes it from storage.
class _CustomFontRow extends StatelessWidget {
  const _CustomFontRow({
    required this.font,
    required this.selected,
    required this.onTap,
    required this.onDelete,
  });

  final CustomFont font;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Material(
      color: selected ? p.controlActive : p.control,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? p.accent : Colors.transparent,
              width: 1.4,
            ),
          ),
          child: Row(
            children: [
              Text(
                'آا',
                style: TextStyle(
                  fontFamily: font.name,
                  fontSize: 20,
                  color: p.text,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      font.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: font.name,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                    Text(
                      'فونت اضافه‌شده شما',
                      style: TextStyle(
                        fontFamily: 'Lalezar',
                        fontSize: 11,
                        color: p.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                HugeIcon(
                  icon: HugeIcons.strokeRoundedTick02,
                  size: 18,
                  color: p.accent,
                ),
              IconButton(
                tooltip: 'حذف فونت',
                onPressed: onDelete,
                icon: HugeIcon(
                  icon: HugeIcons.strokeRoundedDelete02,
                  size: 18,
                  color: p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
