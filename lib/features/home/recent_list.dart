import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/app_theme.dart';
import '../../core/motion/data_word_motion.dart';
import '../../core/motion/data_word_page_transitions.dart';
import '../../core/document_model.dart';
import '../../core/persian.dart';
import '../editor/soft_ui.dart';

/// Swipeable recent-document row (Amir, 2027-01-01):
/// - physical swipe LEFT reveals actions on the right (ویرایش، نمایش،
///   انتقال به پوشه، تغییر نام) and stays open until closed;
/// - physical swipe RIGHT past ~40% (or a fling) deletes, with the row
///   sliding out and collapsing before [onDelete] fires the pending
///   delete + undo bar;
/// - tap opens the editor, long-press toggles the actions (discovery /
///   accessibility).
///
/// Physical directions are used on purpose: in RTL a start/end based
/// dismissible would flip Amir's left/right. No blur in the scrolling
/// list; motion is transform/opacity/size only.
class RecentDocRow extends StatefulWidget {
  const RecentDocRow({
    super.key,
    required this.doc,
    required this.folderName,
    required this.open,
    required this.onOpenChanged,
    required this.onTap,
    required this.onEdit,
    required this.onPreview,
    required this.onMove,
    required this.onRename,
    required this.onDelete,
  });

  final WordDocumentModel doc;
  final String? folderName;

  /// Whether this row's actions are revealed (parent keeps one open).
  final bool open;
  final ValueChanged<bool> onOpenChanged;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onPreview;
  final VoidCallback onMove;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  static const double actionsWidth = 236;
  static const double rowHeight = 78;

  @override
  State<RecentDocRow> createState() => _RecentDocRowState();
}

class _RecentDocRowState extends State<RecentDocRow>
    with TickerProviderStateMixin {
  double _offset = 0;
  double _width = 320;
  bool _deleting = false;
  late final AnimationController _slide;
  late final AnimationController _collapse;
  Animation<double>? _slideAnim;

  bool get _reduceMotion =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  @override
  void initState() {
    super.initState();
    _slide = AnimationController(vsync: this)
      ..addListener(() {
        final anim = _slideAnim;
        if (anim != null) setState(() => _offset = anim.value);
      });
    _collapse = AnimationController(vsync: this, value: 1);
    if (widget.open) _offset = -RecentDocRow.actionsWidth;
  }

  @override
  void didUpdateWidget(RecentDocRow old) {
    super.didUpdateWidget(old);
    if (widget.open != old.open && !_deleting) {
      _animateTo(widget.open ? -RecentDocRow.actionsWidth : 0);
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    _collapse.dispose();
    super.dispose();
  }

  void _animateTo(double target, {VoidCallback? done}) {
    _slide.stop();
    if (_reduceMotion) {
      setState(() => _offset = target);
      done?.call();
      return;
    }
    _slideAnim = Tween<double>(begin: _offset, end: target).animate(
      CurvedAnimation(parent: _slide, curve: DataWordMotion.luxuryEase),
    );
    _slide
      ..duration = DataWordMotion.fast
      ..reset();
    _slide.forward().whenCompleteOrCancel(() => done?.call());
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (_deleting) return;
    _slide.stop();
    setState(() {
      _offset = (_offset + details.delta.dx).clamp(
        -RecentDocRow.actionsWidth - 24,
        _width,
      );
      // Rubber-band past the actions edge.
      if (_offset < -RecentDocRow.actionsWidth) {
        _offset =
            -RecentDocRow.actionsWidth +
            (_offset + RecentDocRow.actionsWidth) * 0.35;
      }
    });
  }

  void _onDragEnd(DragEndDetails details) {
    if (_deleting) return;
    final velocity = details.primaryVelocity ?? 0;
    final deleteThreshold = _width * 0.4;
    if (_offset > deleteThreshold || (velocity > 750 && _offset > 24)) {
      _delete();
      return;
    }
    final openIt = _offset < -64 || (velocity < -550 && _offset < -12);
    if (openIt != widget.open) {
      widget.onOpenChanged(openIt);
    }
    _animateTo(openIt ? -RecentDocRow.actionsWidth : 0);
  }

  void _delete() {
    _deleting = true;
    if (widget.open) widget.onOpenChanged(false);
    _animateTo(
      _width + 32,
      done: () {
        if (!mounted) return;
        if (_reduceMotion) {
          widget.onDelete();
          return;
        }
        _collapse
          ..duration = DataWordMotion.fast
          ..reverse().whenCompleteOrCancel(() {
            if (mounted) widget.onDelete();
          });
      },
    );
  }

  void _closeThen(VoidCallback action) {
    widget.onOpenChanged(false);
    _animateTo(0);
    action();
  }

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    final doc = widget.doc;
    final firstLetter = doc.title.trim().isEmpty
        ? 'س'
        : doc.title.trim().characters.first;
    final meta = [
      Fa.dateTimeLabel(doc.updatedAt),
      '${Fa.digits(doc.wordCount)} واژه',
      'صفحه ${doc.page.size.label}',
      if (widget.folderName != null) 'پوشه ${widget.folderName}',
    ].join('  •  ');
    final deleteReveal = (_offset / (_width * 0.4)).clamp(0.0, 1.0);

    return SizeTransition(
      sizeFactor: _collapse,
      alignment: const Alignment(0, -1),
      child: AnimatedBuilder(
        animation: _collapse,
        builder: (context, child) =>
            Opacity(opacity: _collapse.value.clamp(0.0, 1.0), child: child),
        child: LayoutBuilder(
          builder: (context, constraints) {
            _width = constraints.maxWidth;
            return SizedBox(
              height: RecentDocRow.rowHeight,
              child: Stack(
                children: [
                  // Delete background, revealed on the physical left.
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          AppColors.danger.withValues(alpha: 0.14),
                          AppColors.danger.withValues(alpha: 0.85),
                          deleteReveal,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.only(left: 18),
                      child: Opacity(
                        opacity: _offset > 8 ? 1 : 0,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            HugeIcon(
                              icon: HugeIcons.strokeRoundedDelete02,
                              size: 22,
                              color: deleteReveal > 0.55
                                  ? Colors.white
                                  : AppColors.danger,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'حذف',
                              style: TextStyle(
                                fontFamily: 'Lalezar',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: deleteReveal > 0.55
                                    ? Colors.white
                                    : AppColors.danger,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Actions, revealed on the physical right.
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: RecentDocRow.actionsWidth,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _RowAction(
                          icon: HugeIcons.strokeRoundedPencilEdit01,
                          label: 'ویرایش',
                          primary: true,
                          onTap: () => _closeThen(widget.onEdit),
                        ),
                        _RowAction(
                          icon: HugeIcons.strokeRoundedEye,
                          label: 'نمایش',
                          onTap: () => _closeThen(widget.onPreview),
                        ),
                        _RowAction(
                          icon: HugeIcons.strokeRoundedFolder01,
                          label: 'پوشه',
                          semanticLabel: 'انتقال به پوشه',
                          onTap: () => _closeThen(widget.onMove),
                        ),
                        _RowAction(
                          icon: HugeIcons.strokeRoundedEdit02,
                          label: 'نام',
                          semanticLabel: 'تغییر نام',
                          onTap: () => _closeThen(widget.onRename),
                        ),
                      ],
                    ),
                  ),
                  // The row itself.
                  Transform.translate(
                    offset: Offset(_offset, 0),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragUpdate: _onDragUpdate,
                      onHorizontalDragEnd: _onDragEnd,
                      onTap: () {
                        if (widget.open) {
                          widget.onOpenChanged(false);
                          _animateTo(0);
                        } else {
                          widget.onTap();
                        }
                      },
                      onLongPress: () {
                        final openIt = !widget.open;
                        widget.onOpenChanged(openIt);
                        _animateTo(openIt ? -RecentDocRow.actionsWidth : 0);
                      },
                      child: Semantics(
                        button: true,
                        label: 'سند ${doc.title}، $meta',
                        hint: 'برای گزینه‌ها به چپ بکشید، برای حذف به راست',
                        child: Container(
                          height: RecentDocRow.rowHeight,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: p.card,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: p.border.withValues(alpha: 0.8),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: p.shadow,
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Hero(
                                tag: 'doc-hero-${doc.id}',
                                flightShuttleBuilder: _docFlightShuttle,
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: p.isDark
                                        ? AppColors.emerald
                                        : const Color(0xFFE3EFE7),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      firstLetter,
                                      style: TextStyle(
                                        fontFamily: 'Lalezar',
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
                                        color: p.isDark
                                            ? AppColors.onEmerald
                                            : AppColors.emerald,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      doc.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Lalezar',
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        height: 1.4,
                                        color: p.text,
                                      ),
                                    ),
                                    Text(
                                      meta,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Lalezar',
                                        fontSize: 12,
                                        color: p.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              HugeIcon(
                                icon: HugeIcons.strokeRoundedArrowLeft01,
                                size: 16,
                                color: p.muted.withValues(alpha: 0.6),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RowAction extends StatelessWidget {
  const _RowAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.semanticLabel,
  });

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Semantics(
      button: true,
      label: semanticLabel ?? label,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: SizedBox(
          width: 54,
          height: RecentDocRow.rowHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: primary
                      ? AppColors.emerald
                      : (p.isDark
                            ? const Color(0xFF1F3B30)
                            : const Color(0xFFECECE9)),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: HugeIcon(
                    icon: icon,
                    size: 20,
                    color: primary ? AppColors.onEmerald : p.text,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Lalezar',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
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

/// Read-only preview («نمایش»): real document text in a soft sheet with
/// an edit button. Nothing is faked; empty documents say so.
Future<void> showDocPreviewSheet(
  BuildContext context, {
  required WordDocumentModel doc,
  required String? folderName,
  required VoidCallback onEdit,
}) {
  return showDataWordSheet<void>(
    context,
    isScrollControlled: true,
    builder: (ctx) {
      final p = SoftPalette.of(ctx);
      final text = doc.plainText.trim();
      final meta = [
        Fa.dateTimeLabel(doc.updatedAt),
        '${Fa.digits(doc.wordCount)} واژه',
        'صفحه ${doc.page.size.label}',
        if (folderName != null) 'پوشه $folderName',
        if (doc.sourceFileName != null) 'از ${doc.sourceFileName}',
      ].join('  •  ');
      return Padding(
        padding: EdgeInsets.fromLTRB(
          12,
          12,
          12,
          12 + MediaQuery.paddingOf(ctx).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
          ),
          child: SoftSheet(
            title: 'نمایش سند',
            subtitle: doc.title,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  meta,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Lalezar',
                    fontSize: 12,
                    color: p.muted,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SoftCard(
                    child: SingleChildScrollView(
                      child: text.isEmpty
                          ? Text(
                              'این سند هنوز متنی ندارد.',
                              style: TextStyle(
                                fontFamily: 'Lalezar',
                                fontSize: 14,
                                color: p.muted,
                              ),
                            )
                          : SelectableText(
                              text,
                              style: TextStyle(
                                fontFamily: 'Lalezar',
                                fontSize: 15,
                                height: 1.9,
                                color: p.text,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    onEdit();
                  },
                  icon: HugeIcon(
                    icon: HugeIcons.strokeRoundedPencilEdit01,
                    size: 18,
                    color: AppColors.onEmerald,
                  ),
                  label: const Text(
                    'ویرایش سند',
                    style: TextStyle(fontFamily: 'Lalezar', fontSize: 15),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: AppColors.onEmerald,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// «در حال حذف کردن فایل…» bar above the floating navbar: document
/// title, a draining countdown bar and «بازگردانی». Opaque dark glass
/// look (no blur needed on a fixed bar).
class PendingDeleteBar extends StatefulWidget {
  const PendingDeleteBar({
    super.key,
    required this.title,
    required this.grace,
    required this.onUndo,
  });

  final String title;
  final Duration grace;
  final VoidCallback onUndo;

  @override
  State<PendingDeleteBar> createState() => _PendingDeleteBarState();
}

class _PendingDeleteBarState extends State<PendingDeleteBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _countdown;

  @override
  void initState() {
    super.initState();
    _countdown = AnimationController(vsync: this, duration: widget.grace)
      ..forward();
  }

  @override
  void dispose() {
    _countdown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Semantics(
      liveRegion: true,
      label: 'در حال حذف کردن فایل ${widget.title}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        decoration: BoxDecoration(
          color: const Color(0xFF0D261D),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                HugeIcon(
                  icon: HugeIcons.strokeRoundedDelete02,
                  size: 20,
                  color: const Color(0xFFFF9D8A),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'در حال حذف کردن فایل…',
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Lalezar',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.onEmerald,
                        ),
                      ),
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Lalezar',
                          fontSize: 12,
                          color: AppColors.onEmerald.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: widget.onUndo,
                  icon: HugeIcon(
                    icon: HugeIcons.strokeRoundedUndo,
                    size: 17,
                    color: AppColors.goldDark,
                  ),
                  label: const Text(
                    'بازگردانی',
                    style: TextStyle(
                      fontFamily: 'Lalezar',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.goldDark,
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: AnimatedBuilder(
                animation: _countdown,
                builder: (context, _) => LinearProgressIndicator(
                  value: reduceMotion ? 1 : math.max(0, 1 - _countdown.value),
                  minHeight: 4,
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  valueColor: const AlwaysStoppedAnimation(AppColors.goldDark),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Doc Hero flight: transparent Material, radius morphs 12→24, the
/// title letter stays fitted so the font never jumps.
Widget _docFlightShuttle(
  BuildContext context,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromContext,
  BuildContext toContext,
) {
  final hero =
      (direction == HeroFlightDirection.push
              ? toContext.widget
              : fromContext.widget)
          as Hero;
  return AnimatedBuilder(
    animation: animation,
    builder: (context, child) => Material(
      type: MaterialType.transparency,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12 + 12 * animation.value),
        child: FittedBox(fit: BoxFit.contain, child: child),
      ),
    ),
    child: hero.child,
  );
}
