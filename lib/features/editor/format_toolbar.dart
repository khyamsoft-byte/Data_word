import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/app_theme.dart';
import '../../core/glass.dart';
import '../../core/persian.dart';

/// Fixed liquid-glass formatting toolbar (never inside the scrolling page).
class FormatToolbar extends StatelessWidget {
  const FormatToolbar({super.key, required this.controller});

  final QuillController controller;

  bool _active(String key) =>
      controller.getSelectionStyle().attributes.containsKey(key);

  void _toggle(Attribute<dynamic> attribute, String key) {
    if (_active(key)) {
      controller.formatSelection(Attribute.clone(attribute, null));
    } else {
      controller.formatSelection(attribute);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final style = controller.getSelectionStyle().attributes;
        return GlassSurface(
          borderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _ToolButton(
                  icon: HugeIcons.strokeRoundedUndo,
                  tooltip: 'واگرد',
                  enabled: controller.hasUndo,
                  onTap: controller.undo,
                ),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedRedo,
                  tooltip: 'از نو',
                  enabled: controller.hasRedo,
                  onTap: controller.redo,
                ),
                const _Divider(),
                _MenuButton(
                  icon: HugeIcons.strokeRoundedHeading01,
                  tooltip: 'سبک پاراگراف',
                  items: const [
                    ('متن معمولی', null),
                    ('عنوان ۱', 1),
                    ('عنوان ۲', 2),
                    ('عنوان ۳', 3),
                  ],
                  onSelected: (level) => controller.formatSelection(
                    level == null
                        ? Attribute.clone(Attribute.h1, null)
                        : Attribute.clone(Attribute.header, level),
                  ),
                ),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedRightToLeftBlockQuote,
                  tooltip: 'نقل‌قول',
                  active: _active(Attribute.blockQuote.key),
                  onTap: () =>
                      _toggle(Attribute.blockQuote, Attribute.blockQuote.key),
                ),
                const _Divider(),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedTextBold,
                  tooltip: 'پررنگ',
                  active: _active(Attribute.bold.key),
                  onTap: () => _toggle(Attribute.bold, Attribute.bold.key),
                ),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedTextItalic,
                  tooltip: 'کج',
                  active: _active(Attribute.italic.key),
                  onTap: () => _toggle(Attribute.italic, Attribute.italic.key),
                ),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedTextUnderline,
                  tooltip: 'زیرخط',
                  active: _active(Attribute.underline.key),
                  onTap: () =>
                      _toggle(Attribute.underline, Attribute.underline.key),
                ),
                _MenuButton(
                  icon: HugeIcons.strokeRoundedTextFont,
                  tooltip: 'اندازه قلم',
                  items: [
                    for (final size in [11, 12, 13, 14, 16, 18, 20, 24, 28])
                      (Fa.digits(size), size),
                  ],
                  onSelected: (size) => controller.formatSelection(
                    Attribute.clone(Attribute.size, size),
                  ),
                ),
                _ColorButton(
                  icon: HugeIcons.strokeRoundedTextColor,
                  tooltip: 'رنگ متن',
                  onPicked: (hex) => controller.formatSelection(
                    Attribute.clone(Attribute.color, hex),
                  ),
                ),
                _ColorButton(
                  icon: HugeIcons.strokeRoundedHighlighter,
                  tooltip: 'هایلایت',
                  highlight: true,
                  onPicked: (hex) => controller.formatSelection(
                    Attribute.clone(Attribute.background, hex),
                  ),
                ),
                const _Divider(),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedTextAlignRight,
                  tooltip: 'راست‌چین',
                  active: style[Attribute.align.key]?.value == 'right',
                  onTap: () => controller.formatSelection(
                    Attribute.clone(Attribute.align, 'right'),
                  ),
                ),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedTextAlignCenter,
                  tooltip: 'وسط‌چین',
                  active: style[Attribute.align.key]?.value == 'center',
                  onTap: () => controller.formatSelection(
                    Attribute.clone(Attribute.align, 'center'),
                  ),
                ),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedTextAlignLeft,
                  tooltip: 'چپ‌چین',
                  active: style[Attribute.align.key]?.value == 'left',
                  onTap: () => controller.formatSelection(
                    Attribute.clone(Attribute.align, 'left'),
                  ),
                ),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedTextAlignJustify,
                  tooltip: 'هم‌تراز',
                  active: style[Attribute.align.key]?.value == 'justify',
                  onTap: () => controller.formatSelection(
                    Attribute.clone(Attribute.align, 'justify'),
                  ),
                ),
                const _Divider(),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedRightToLeftListBullet,
                  tooltip: 'فهرست نشانه‌دار',
                  active: style[Attribute.list.key]?.value == 'bullet',
                  onTap: () => _toggle(Attribute.ul, Attribute.list.key),
                ),
                _ToolButton(
                  icon: HugeIcons.strokeRoundedRightToLeftListNumber,
                  tooltip: 'فهرست شماره‌دار',
                  active: style[Attribute.list.key]?.value == 'ordered',
                  onTap: () => _toggle(Attribute.ol, Attribute.list.key),
                ),
                _MenuButton(
                  icon: HugeIcons.strokeRoundedTextIndent01,
                  tooltip: 'فاصله خط‌ها',
                  items: const [
                    ('۱', 1.0),
                    ('۱٫۱۵', 1.15),
                    ('۱٫۵', 1.5),
                    ('۲', 2.0),
                  ],
                  onSelected: (value) => controller.formatSelection(
                    Attribute.clone(Attribute.lineHeight, value),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 26,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    color: Theme.of(context).dividerColor,
  );
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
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
    final theme = Theme.of(context);
    final color = !enabled
        ? theme.disabledColor
        : active
        ? AppColors.onEmerald
        : theme.colorScheme.onSurface;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? AppColors.emerald : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: HugeIcon(icon: icon, color: color, size: 21),
          ),
        ),
      ),
    );
  }
}

class _MenuButton<T> extends StatelessWidget {
  const _MenuButton({
    required this.icon,
    required this.tooltip,
    required this.items,
    required this.onSelected,
  });

  final List<List<dynamic>> icon;
  final String tooltip;
  final List<(String, T)> items;
  final void Function(T) onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      tooltip: tooltip,
      icon: HugeIcon(
        icon: icon,
        color: Theme.of(context).colorScheme.onSurface,
        size: 21,
      ),
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final (label, value) in items)
          PopupMenuItem<T>(value: value, child: Text(label)),
      ],
    );
  }
}

class _ColorButton extends StatelessWidget {
  const _ColorButton({
    required this.icon,
    required this.tooltip,
    required this.onPicked,
    this.highlight = false,
  });

  final List<List<dynamic>> icon;
  final String tooltip;
  final void Function(String? hex) onPicked;
  final bool highlight;

  static const _textColors = [
    '#1A1A1A',
    '#064E3B',
    '#C9A227',
    '#B3261E',
    '#1D4ED8',
    '#6D28D9',
    '#666666',
  ];
  static const _highlightColors = [
    '#FFF3B0',
    '#D3F9D8',
    '#D0EBFF',
    '#FFE3E3',
    '#E5DBFF',
    '#F7F1E3',
  ];

  @override
  Widget build(BuildContext context) {
    final colors = highlight ? _highlightColors : _textColors;
    return PopupMenuButton<String?>(
      tooltip: tooltip,
      icon: HugeIcon(
        icon: icon,
        color: Theme.of(context).colorScheme.onSurface,
        size: 21,
      ),
      onSelected: onPicked,
      itemBuilder: (_) => [
        PopupMenuItem<String?>(
          value: null,
          child: Text(highlight ? 'بدون هایلایت' : 'رنگ پیش‌فرض'),
        ),
        for (final hex in colors)
          PopupMenuItem<String?>(
            value: hex,
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: Color(int.parse('FF${hex.substring(1)}', radix: 16)),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.black26),
                  ),
                ),
                const SizedBox(width: 10),
                Text(hex),
              ],
            ),
          ),
      ],
    );
  }
}
