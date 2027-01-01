import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/app_theme.dart';
import '../../core/document_model.dart';
import '../../core/persian.dart';
import '../editor/soft_ui.dart';
import '../library/library_cubit.dart';

/// Glass folder cards for the dashboard, an independent Flutter take on
/// the Glassmorphism Folder Cards reference Amir sent (2027-01-01):
/// three layers — a back panel with a folder tab and gradient artwork,
/// real document sheets peeking out of the pocket, and a frosted front
/// panel. The front glass is faked with gradients/highlights (no
/// BackdropFilter inside the scrolling grid, per ui-ux-pro-max
/// performance priority); tap animates the sheets up into a fan and
/// tilts the front panel, then the folder sheet opens.

typedef OpenDocCallback = void Function(WordDocumentModel doc);
typedef NewInFolderCallback = void Function(DocumentFolder folder);

/// «پوشه‌ها» section: header + new-folder capsule + two-column grid.
class FoldersSection extends StatelessWidget {
  const FoldersSection({
    super.key,
    required this.onOpenDoc,
    required this.onNewInFolder,
  });

  final OpenDocCallback onOpenDoc;
  final NewInFolderCallback onNewInFolder;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BlocBuilder<LibraryCubit, LibraryState>(
      builder: (context, state) {
        if (state.status != LibraryStatus.ready) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'پوشه‌ها',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppColors.onEmerald : AppColors.emerald,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'پوشه جدید',
                    child: Material(
                      color: isDark ? AppColors.darkSurface : Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _createFolder(context),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color:
                                  (isDark
                                          ? AppColors.goldDark
                                          : AppColors.goldLight)
                                      .withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              HugeIcon(
                                icon: HugeIcons.strokeRoundedPlusSign,
                                size: 17,
                                color: isDark
                                    ? AppColors.goldDark
                                    : AppColors.emerald,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'پوشه جدید',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? AppColors.onEmerald
                                      : AppColors.emerald,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (state.folders.isEmpty)
                _EmptyFoldersCard(onCreate: () => _createFolder(context))
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cardWidth = (constraints.maxWidth - 12) / 2;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final folder in state.folders)
                          SizedBox(
                            width: cardWidth,
                            child: GlassFolderCard(
                              folder: folder,
                              docs: state.docsInFolder(folder.id),
                              onOpen: () => showFolderDocsSheet(
                                context,
                                folder: folder,
                                onOpenDoc: onOpenDoc,
                                onNewInFolder: onNewInFolder,
                              ),
                              onAdd: () => onNewInFolder(folder),
                              onRename: () => _renameFolder(context, folder),
                              onDelete: () => _deleteFolder(context, folder),
                            ),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _createFolder(BuildContext context) async {
    final name = await showFolderNameDialog(context, title: 'پوشه جدید');
    if (name != null && context.mounted) {
      await context.read<LibraryCubit>().createFolder(name);
    }
  }

  Future<void> _renameFolder(
    BuildContext context,
    DocumentFolder folder,
  ) async {
    final name = await showFolderNameDialog(
      context,
      title: 'تغییر نام پوشه',
      initial: folder.name,
    );
    if (name != null && context.mounted) {
      await context.read<LibraryCubit>().renameFolder(folder, name);
    }
  }

  Future<void> _deleteFolder(
    BuildContext context,
    DocumentFolder folder,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف پوشه'),
        content: Text(
          'پوشه «${folder.name}» حذف شود؟ سندهای داخل آن حذف نمی‌شوند و بدون پوشه می‌مانند.',
          style: const TextStyle(fontFamily: 'Vazirmatn', height: 1.8),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف پوشه'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<LibraryCubit>().deleteFolder(folder.id);
    }
  }
}

class _EmptyFoldersCard extends StatelessWidget {
  const _EmptyFoldersCard({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return CustomPaint(
      painter: _DashedBorderPainter(color: p.muted.withValues(alpha: 0.55)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          children: [
            HugeIcon(
              icon: HugeIcons.strokeRoundedFolder01,
              size: 30,
              color: p.muted,
            ),
            const SizedBox(height: 8),
            Text(
              'اولین پوشه را بسازید تا سندها مرتب شوند.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 13.5,
                color: p.muted,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedPlusSign,
                color: AppColors.onEmerald,
                size: 18,
              ),
              label: const Text('ساخت پوشه'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(24),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 7), paint);
        d += 13;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}

/// Persian soft dialog for creating / renaming a folder.
Future<String?> showFolderNameDialog(
  BuildContext context, {
  required String title,
  String initial = '',
}) async {
  final controller = TextEditingController(text: initial);
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) {
      final p = SoftPalette.of(ctx);
      return AlertDialog(
        backgroundColor: p.sheet,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          title,
          style: const TextStyle(
            fontFamily: 'Vazirmatn',
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => Navigator.pop(ctx, v),
          decoration: InputDecoration(
            hintText: 'نام پوشه، مثلاً قراردادها',
            filled: true,
            fillColor: p.card,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: p.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: p.border),
            ),
          ),
          style: const TextStyle(fontFamily: 'Vazirmatn'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('ذخیره'),
          ),
        ],
      );
    },
  );
  controller.dispose();
  if (name == null || name.trim().isEmpty) return null;
  return name.trim();
}

/// Sheet listing a folder's real documents.
Future<void> showFolderDocsSheet(
  BuildContext context, {
  required DocumentFolder folder,
  required OpenDocCallback onOpenDoc,
  required NewInFolderCallback onNewInFolder,
}) {
  final library = context.read<LibraryCubit>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final p = SoftPalette.of(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: SoftSheet(
          title: folder.name,
          child: BlocProvider.value(
            value: library,
            child: BlocBuilder<LibraryCubit, LibraryState>(
              builder: (ctx, state) {
                final docs = state.docsInFolder(folder.id);
                return ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.62,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${Fa.digits(docs.length)} سند در این پوشه',
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 12.5,
                          color: p.muted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Flexible(
                        child: docs.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 20,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    HugeIcon(
                                      icon: HugeIcons.strokeRoundedFolderOpen,
                                      size: 34,
                                      color: p.muted,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'این پوشه هنوز خالی است.',
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        color: p.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                itemCount: docs.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final doc = docs[i];
                                  return Material(
                                    color: p.card,
                                    borderRadius: BorderRadius.circular(18),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(18),
                                      onTap: () {
                                        Navigator.pop(ctx);
                                        onOpenDoc(doc);
                                      },
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minHeight: 56,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          border: Border.all(
                                            color: p.border.withValues(
                                              alpha: 0.7,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 40,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                color: p.control,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Center(
                                                child: HugeIcon(
                                                  icon: HugeIcons
                                                      .strokeRoundedDoc01,
                                                  size: 19,
                                                  color: p.accent,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    doc.title,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontFamily: 'Vazirmatn',
                                                      fontSize: 14.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: p.text,
                                                    ),
                                                  ),
                                                  Text(
                                                    '${Fa.digits(doc.wordCount)} واژه • آخرین ویرایش ${Fa.dateTimeLabel(doc.updatedAt)}',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontFamily: 'Vazirmatn',
                                                      fontSize: 11.5,
                                                      color: p.muted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            HugeIcon(
                                              icon: HugeIcons
                                                  .strokeRoundedArrowLeft01,
                                              size: 18,
                                              color: p.muted,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          onNewInFolder(folder);
                        },
                        icon: const HugeIcon(
                          icon: HugeIcons.strokeRoundedPlusSign,
                          color: AppColors.onEmerald,
                          size: 18,
                        ),
                        label: const Text('سند جدید در این پوشه'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

/// Sheet to move a document into a folder (or out of all folders).
Future<void> showMoveToFolderSheet(
  BuildContext context, {
  required WordDocumentModel doc,
}) {
  final library = context.read<LibraryCubit>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final p = SoftPalette.of(ctx);
      Widget row({
        required List<List<dynamic>> icon,
        required String label,
        required bool selected,
        required VoidCallback onTap,
      }) {
        return Material(
          color: selected ? p.controlActive : p.card,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 54),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected
                      ? p.accent.withValues(alpha: 0.6)
                      : p.border.withValues(alpha: 0.7),
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  HugeIcon(icon: icon, size: 21, color: p.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 14.5,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: p.text,
                      ),
                    ),
                  ),
                  if (selected)
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedCheckmarkCircle01,
                      size: 21,
                      color: p.accent,
                    ),
                ],
              ),
            ),
          ),
        );
      }

      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: SoftSheet(
          title: 'انتقال به پوشه',
          subtitle: doc.title,
          child: BlocProvider.value(
            value: library,
            child: BlocBuilder<LibraryCubit, LibraryState>(
              builder: (ctx, state) {
                return ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(ctx).height * 0.62,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        row(
                          icon: HugeIcons.strokeRoundedDoc01,
                          label: 'بدون پوشه',
                          selected: doc.folderId == null,
                          onTap: () async {
                            await library.moveDocument(doc.id, null);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                        ),
                        for (final folder in state.folders) ...[
                          const SizedBox(height: 8),
                          row(
                            icon: HugeIcons.strokeRoundedFolder01,
                            label:
                                '${folder.name} (${Fa.digits(state.docsInFolder(folder.id).length)})',
                            selected: doc.folderId == folder.id,
                            onTap: () async {
                              await library.moveDocument(doc.id, folder.id);
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                          ),
                        ],
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final name = await showFolderNameDialog(
                              ctx,
                              title: 'پوشه جدید',
                            );
                            if (name == null) return;
                            final folder = await library.createFolder(name);
                            await library.moveDocument(doc.id, folder.id);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          icon: HugeIcon(
                            icon: HugeIcons.strokeRoundedPlusSign,
                            size: 18,
                            color: p.accent,
                          ),
                          label: const Text('ساخت پوشه جدید و انتقال'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

/// One glass folder card. Tap fans the sheets out, then [onOpen] fires.
class GlassFolderCard extends StatefulWidget {
  const GlassFolderCard({
    super.key,
    required this.folder,
    required this.docs,
    required this.onOpen,
    required this.onAdd,
    required this.onRename,
    required this.onDelete,
  });

  final DocumentFolder folder;
  final List<WordDocumentModel> docs;
  final VoidCallback onOpen;
  final VoidCallback onAdd;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  State<GlassFolderCard> createState() => _GlassFolderCardState();
}

class _GlassFolderCardState extends State<GlassFolderCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  bool _opening = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _tap() async {
    if (_opening) return;
    _opening = true;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!reduceMotion) {
      await _controller.forward();
      await Future<void>.delayed(const Duration(milliseconds: 90));
    }
    if (mounted) widget.onOpen();
    if (mounted && !reduceMotion) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted) await _controller.reverse();
    }
    _opening = false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final verdant = widget.folder.verdant;
    final sheets = widget.docs.take(3).toList();
    return Semantics(
      button: true,
      label: 'پوشه ${widget.folder.name}، ${Fa.digits(widget.docs.length)} سند',
      child: SizedBox(
        height: 218,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = Curves.easeOutCubic.transform(_controller.value);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                // Back panel with folder tab + gradient artwork.
                Positioned.fill(
                  top: 16,
                  child: ClipPath(
                    clipper: const _FolderBackClipper(),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: verdant
                              ? const [
                                  Color(0xFF2E6B52),
                                  AppColors.emerald,
                                  Color(0xFF173024),
                                ]
                              : (isDark
                                    ? const [
                                        Color(0xFF3A4A42),
                                        Color(0xFF24352C),
                                        Color(0xFF16241D),
                                      ]
                                    : const [
                                        Color(0xFFF3EAD2),
                                        Color(0xFFE7DFC8),
                                        Color(0xFFD8D2BC),
                                      ]),
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            left: -24,
                            top: -30,
                            child: Container(
                              width: 110,
                              height: 110,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    (verdant
                                            ? AppColors.goldDark
                                            : Colors.white)
                                        .withValues(alpha: 0.5),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: -18,
                            bottom: -34,
                            child: Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    (verdant
                                            ? const Color(0xFF7FB69A)
                                            : AppColors.goldLight)
                                        .withValues(alpha: 0.4),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Real document sheets peeking out of the pocket.
                for (var i = 0; i < 3; i++)
                  _sheet(
                    index: i,
                    t: t,
                    title: i < sheets.length ? sheets[i].title : null,
                    isDark: isDark,
                  ),
                // Frosted front glass (fake glass: gradient + rim, no blur).
                Positioned(
                  left: 0,
                  right: 0,
                  top: 92,
                  bottom: 0,
                  child: Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateX(-0.16 * t),
                    child: ClipPath(
                      clipper: const _FolderFrontClipper(),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isDark
                                ? [
                                    Colors.white.withValues(alpha: 0.16),
                                    const Color(0xFF0C1F1A)
                                        .withValues(alpha: 0.72),
                                    const Color(0xFF081511)
                                        .withValues(alpha: 0.96),
                                  ]
                                : [
                                    Colors.white.withValues(alpha: 0.38),
                                    Colors.white.withValues(alpha: 0.72),
                                    Colors.white.withValues(alpha: 0.96),
                                  ],
                          ),
                        ),
                        child: Stack(
                          children: [
                            // Top highlight streak (crystal edge light).
                            Positioned(
                              top: 0,
                              left: 18,
                              right: 18,
                              child: Container(
                                height: 1.6,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.transparent,
                                      Colors.white.withValues(alpha: 0.95),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _FrontRimPainter(isDark: isDark),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Whole-card tap target under the action buttons.
                Positioned.fill(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: _tap,
                    ),
                  ),
                ),
                // Label + count on the front glass.
                Positioned(
                  right: 16,
                  bottom: 16,
                  left: 76,
                  child: IgnorePointer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.folder.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppColors.onEmerald
                                : const Color(0xFF1E2A23),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${Fa.digits(widget.docs.length)} سند',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFB7C9BE)
                                : const Color(0xFF4C554C),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // + key: new document inside this folder.
                Positioned(
                  left: 14,
                  bottom: 14,
                  child: Semantics(
                    button: true,
                    label: 'سند جدید در پوشه ${widget.folder.name}',
                    child: Material(
                      color: isDark ? AppColors.onEmerald : AppColors.emerald,
                      borderRadius: BorderRadius.circular(16),
                      elevation: 3,
                      shadowColor: Colors.black.withValues(alpha: 0.35),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: widget.onAdd,
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: HugeIcon(
                              icon: HugeIcons.strokeRoundedPlusSign,
                              size: 23,
                              color: isDark
                                  ? AppColors.emerald
                                  : AppColors.onEmerald,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // … menu: rename / delete folder.
                Positioned(
                  left: 8,
                  top: 34,
                  child: Semantics(
                    button: true,
                    label: 'گزینه‌های پوشه ${widget.folder.name}',
                    child: PopupMenuButton<String>(
                      tooltip: 'گزینه‌های پوشه',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      icon: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: isDark ? 0.16 : 0.55,
                          ),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Center(
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedMoreHorizontal,
                            size: 20,
                            color: isDark
                                ? AppColors.onEmerald
                                : const Color(0xFF2A332B),
                          ),
                        ),
                      ),
                      onSelected: (value) {
                        if (value == 'rename') widget.onRename();
                        if (value == 'delete') widget.onDelete();
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'rename',
                          child: Text('تغییر نام پوشه'),
                        ),
                        PopupMenuItem(value: 'delete', child: Text('حذف پوشه')),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _sheet({
    required int index,
    required double t,
    required String? title,
    required bool isDark,
  }) {
    // index 0 = front-most sheet (newest), 2 = back sheet.
    final slot = index - 1; // -1, 0, 1
    final restTop = 44.0 + index * 7;
    final lift = 30.0 * t;
    return Positioned(
      left: 22 + index * 5,
      right: 22 + index * 5,
      top: restTop - lift,
      height: 118,
      child: Transform.translate(
        offset: Offset(slot * 20 * t, 0),
        child: Transform.rotate(
          angle: (slot * 0.035) + (slot * 0.10 * t),
          alignment: Alignment.bottomCenter,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF24352C) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.07),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.14),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.onEmerald
                          : const Color(0xFF2A332B),
                    ),
                  )
                else
                  Container(
                    width: 52,
                    height: 7,
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white : Colors.black).withValues(
                        alpha: 0.14,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                const SizedBox(height: 7),
                for (final w in const [0.92, 0.78, 0.55])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerRight,
                      widthFactor: w,
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: (isDark ? Colors.white : Colors.black)
                              .withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Back panel outline: folder tab raised on the right (RTL start side).
class _FolderBackClipper extends CustomClipper<Path> {
  const _FolderBackClipper();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    const r = 24.0;
    return Path()
      ..moveTo(r, 26)
      ..lineTo(w * 0.42, 26)
      ..quadraticBezierTo(w * 0.52, 26, w * 0.56, 10)
      ..quadraticBezierTo(w * 0.58, 0, w * 0.66, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, 26 + r)
      ..quadraticBezierTo(0, 26, r, 26)
      ..close();
  }

  @override
  bool shouldReclip(_FolderBackClipper old) => false;
}

/// Front glass outline: pocket edge dipping in the middle.
class _FolderFrontClipper extends CustomClipper<Path> {
  const _FolderFrontClipper();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    const r = 24.0;
    return Path()
      ..moveTo(r, 0)
      ..lineTo(w * 0.34, 0)
      ..quadraticBezierTo(w * 0.46, 0, w * 0.52, 16)
      ..quadraticBezierTo(w * 0.56, 26, w * 0.68, 26)
      ..lineTo(w - r, 26)
      ..quadraticBezierTo(w, 26, w, 26 + r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
  }

  @override
  bool shouldReclip(_FolderFrontClipper old) => false;
}

class _FrontRimPainter extends CustomPainter {
  const _FrontRimPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final path = const _FolderFrontClipper().getClip(size);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: isDark ? 0.55 : 0.95),
          Colors.white.withValues(alpha: isDark ? 0.18 : 0.4),
          Colors.white.withValues(alpha: isDark ? 0.08 : 0.2),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_FrontRimPainter old) => old.isDark != isDark;
}
