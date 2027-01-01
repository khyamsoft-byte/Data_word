import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/app_theme.dart';
import '../../core/motion/data_word_page_transitions.dart';
import '../../core/document_model.dart';
import '../../core/persian.dart';
import '../editor/soft_ui.dart';
import '../library/library_cubit.dart';

/// Glass folder cards rebuilt to Amir's Dart GlassFolderCard spec
/// (2027-01-01): 340x272 base geometry + 54 headroom, exact back/front
/// paths, procedural liquid art presets, real document sheets that lift
/// and fan on open, bottom-hinged frosted front (fake glass gradient,
/// no backdrop blur since the stage-1 perf fix), keycap add/more
/// buttons. Label is mirrored to
/// bottom-right and keycaps to bottom-left for Persian RTL.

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
                              Image.asset(
                                'assets/images/folder_new.webp',
                                width: 30,
                                height: 30,
                                fit: BoxFit.contain,
                                cacheWidth: 90,
                                cacheHeight: 90,
                                excludeFromSemantics: true,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'پوشه جدید',
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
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
                            child: Hero(
                              tag: 'folder-hero-${folder.id}',
                              flightShuttleBuilder: _folderFlightShuttle,
                              child: GlassFolderCard(
                                folder: folder,
                                docs: state.docsInFolder(folder.id),
                                onOpenDoc: onOpenDoc,
                                onShowAll: () => showFolderDocsSheet(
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
          style: const TextStyle(fontFamily: 'Lalezar', height: 1.8),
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
            Image.asset(
              'assets/images/folder_new.webp',
              width: 76,
              height: 76,
              fit: BoxFit.contain,
              cacheWidth: 228,
              cacheHeight: 228,
              excludeFromSemantics: true,
            ),
            const SizedBox(height: 8),
            Text(
              'اولین پوشه را بسازید تا سندها مرتب شوند.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Lalezar',
                fontSize: 13.5,
                color: p.muted,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onCreate,
              icon: Image.asset(
                'assets/images/folder_new.webp',
                width: 24,
                height: 24,
                fit: BoxFit.contain,
                cacheWidth: 72,
                cacheHeight: 72,
                excludeFromSemantics: true,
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
            fontFamily: 'Lalezar',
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
          style: const TextStyle(fontFamily: 'Lalezar'),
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
  return showDataWordSheet<void>(
    context,
    isScrollControlled: true,
    builder: (ctx) {
      final p = SoftPalette.of(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: Hero(
          tag: 'folder-hero-${folder.id}',
          flightShuttleBuilder: _folderFlightShuttle,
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
                            fontFamily: 'Lalezar',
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
                                          fontFamily: 'Lalezar',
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
                                                        fontFamily: 'Lalezar',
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
                                                        fontFamily: 'Lalezar',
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
        ),
      );
    },
  );
}

Future<void> showMoveToFolderSheet(
  BuildContext context, {
  required WordDocumentModel doc,
}) {
  final library = context.read<LibraryCubit>();
  return showDataWordSheet<void>(
    context,
    isScrollControlled: true,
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
                        fontFamily: 'Lalezar',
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

/// One glass folder card, geometry and motion exactly as Amir's Dart
/// GlassFolderCard: base 340x272 + 54 headroom, scaled to the grid cell.
/// Tap opens (sheets lift and fan, front panel hinges forward) and the
/// exposed sheets open their document; tap again closes. When the folder
/// holds more documents than the four visible sheets, «همه اسناد» opens
/// the full folder sheet.
class GlassFolderCard extends StatefulWidget {
  const GlassFolderCard({
    super.key,
    required this.folder,
    required this.docs,
    required this.onOpenDoc,
    required this.onShowAll,
    required this.onAdd,
    required this.onRename,
    required this.onDelete,
  });

  final DocumentFolder folder;
  final List<WordDocumentModel> docs;
  final OpenDocCallback onOpenDoc;
  final VoidCallback onShowAll;
  final VoidCallback onAdd;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  State<GlassFolderCard> createState() => _GlassFolderCardState();
}

enum _FolderArt { aurora, ember, dusk, glacier, verdant }

class _GlassFolderCardState extends State<GlassFolderCard>
    with SingleTickerProviderStateMixin {
  static const double _baseW = 340;
  static const double _baseH = 272;
  static const double _headroom = 54;
  static const double _frontTop = 74;
  static const double _frontH = _baseH - _frontTop;
  static const double _sheetW = 272;
  static const double _sheetH = 184;
  static const int _maxVisible = 4;

  bool _open = false;
  bool _hovered = false;
  bool _pressed = false;
  bool _dropping = false;
  Offset _pointer = Offset.zero; // -1..1, mouse parallax only

  late final AnimationController _bumpCtrl;
  late final Animation<double> _bumpScaleX;
  late final Animation<double> _bumpScaleY;

  @override
  void initState() {
    super.initState();
    _bumpCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _bumpScaleX = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.022), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 1.022, end: 0.995), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 0.995, end: 1.0), weight: 30),
    ]).animate(CurvedAnimation(parent: _bumpCtrl, curve: Curves.easeOutCubic));
    _bumpScaleY = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.972), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 0.972, end: 1.008), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 1.008, end: 1.0), weight: 30),
    ]).animate(CurvedAnimation(parent: _bumpCtrl, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _bumpCtrl.dispose();
    super.dispose();
  }

  _FolderArt get _art {
    const order = [
      _FolderArt.verdant,
      _FolderArt.aurora,
      _FolderArt.glacier,
      _FolderArt.dusk,
      _FolderArt.ember,
    ];
    return order[widget.folder.seed.abs() % order.length];
  }

  void _toggleOpen() => setState(() => _open = !_open);

  Future<void> _handleAdd(bool reduceMotion) async {
    if (_dropping) return;
    if (reduceMotion) {
      widget.onAdd();
      return;
    }
    // New sheet drops into the pocket and the front panel bumps, then the
    // editor opens with the new document inside this folder.
    setState(() => _dropping = true);
    _bumpCtrl.forward(from: 0);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    setState(() => _dropping = false);
    widget.onAdd();
  }

  double _fanSlot(int index, int count) =>
      count <= 1 ? 0.0 : (index / (count - 1)) * 2.0 - 1.0;

  Offset _seededJitter(int seed) {
    final rng = math.Random(seed);
    return Offset(
      (rng.nextDouble() - 0.5) * 10,
      (rng.nextDouble() - 0.5) * 3.2,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final ink = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF141416);
    final inkSoft = ink.withValues(alpha: isDark ? 0.58 : 0.55);
    final active = _hovered || _pressed;

    // Motion parameters from Amir's code (hinge/spread/fan), with lift
    // raised at his request so sheet heads peek out of the pocket even
    // when closed: nearest sheet top = headroom+96+lift, front panel
    // top edge = headroom+74=128. Closed top 92 (36 above the glass,
    // title readable), hover/press 78, open 54. Stack steps keep the
    // rearmost of four sheets inside the card (tops 56 / 48 / 12).
    final double hingeDeg = _open ? -24 : (active ? -11 : 0);
    final double lift = _open ? -96 : (active ? -72 : -58);
    final double spread = _open ? 40 : (active ? 8 : 0);
    final double fanDeg = _open ? 5 : (active ? 1.4 : 0);
    final double stackStep = _open ? 14 : (active ? 10 : 12);

    // Newest document nearest the glass (front of the stack).
    final visible = widget.docs.take(_maxVisible).toList().reversed.toList();
    final metaLine = '${Fa.digits(widget.docs.length)} سند';

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final scale = width / _baseW;
        return RepaintBoundary(
          child: Semantics(
            button: true,
            label:
                'پوشه ${widget.folder.name}، ${Fa.digits(widget.docs.length)} سند',
            child: SizedBox(
              width: width,
              height: (_baseH + _headroom) * scale,
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: _baseW,
                  height: _baseH + _headroom,
                  child: MouseRegion(
                    onEnter: (e) {
                      if (e.kind == PointerDeviceKind.mouse) {
                        setState(() => _hovered = true);
                      }
                    },
                    onExit: (_) => setState(() {
                      _hovered = false;
                      _pointer = Offset.zero;
                    }),
                    onHover: (event) {
                      if (event.kind != PointerDeviceKind.mouse ||
                          reduceMotion) {
                        return;
                      }
                      final nx = (event.localPosition.dx / _baseW) * 2 - 1;
                      final ny =
                          (event.localPosition.dy / (_baseH + _headroom)) * 2 -
                          1;
                      setState(
                        () =>
                            _pointer = Offset(nx.clamp(-1, 1), ny.clamp(-1, 1)),
                      );
                    },
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0007)
                        ..rotateX(_pointer.dy * -0.05)
                        ..rotateY(_pointer.dx * 0.07),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Soft ambient shadow.
                          Positioned(
                            left: 18 - _pointer.dx * 8,
                            right: 18 + _pointer.dx * 8,
                            bottom: -6,
                            height: 60,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(40),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDark ? 0.62 : 0.28,
                                    ),
                                    blurRadius: 28,
                                    spreadRadius: -4,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Layer 1: back panel, curved tab, liquid art.
                          Positioned(
                            left: 0,
                            top: _headroom,
                            width: _baseW,
                            height: _baseH,
                            child: GestureDetector(
                              onTap: _toggleOpen,
                              child: ClipPath(
                                clipper: const _BackFolderClipper(),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Transform.translate(
                                      offset: Offset(
                                        _pointer.dx * -7,
                                        _pointer.dy * -6,
                                      ),
                                      child: CustomPaint(
                                        painter: _LiquidArtPainter(
                                          preset: _art,
                                          seed: widget.folder.seed,
                                        ),
                                      ),
                                    ),
                                    const DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          stops: [0, 0.25, 1],
                                          colors: [
                                            Color(0x38FFFFFF),
                                            Color(0x00FFFFFF),
                                            Color(0x00FFFFFF),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            top: _headroom,
                            width: _baseW,
                            height: _baseH,
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _RimPainter(
                                  pathBuilder: _buildBackPath,
                                  color: Colors.white.withValues(
                                    alpha: isDark ? 0.16 : 0.45,
                                  ),
                                  strokeWidth: 1.0,
                                ),
                              ),
                            ),
                          ),

                          // Layer 2: real document sheets in the pocket.
                          if (visible.isEmpty)
                            for (var v = 0; v < 2; v++)
                              _sheetPositioned(
                                key: ValueKey('blank-$v'),
                                index: v,
                                count: 2,
                                lift: lift,
                                spread: spread,
                                fanDeg: fanDeg,
                                stackStep: stackStep,
                                reduceMotion: reduceMotion,
                                child: _FolderSheet(
                                  doc: null,
                                  isDark: isDark,
                                  interactive: false,
                                  onTap: null,
                                ),
                              )
                          else
                            for (var v = 0; v < visible.length; v++)
                              _sheetPositioned(
                                key: ValueKey('sheet-${visible[v].id}'),
                                index: v,
                                count: visible.length,
                                lift: lift,
                                spread: spread,
                                fanDeg: fanDeg,
                                stackStep: stackStep,
                                reduceMotion: reduceMotion,
                                jitterSeed: visible[v].id.hashCode,
                                child: _FolderSheet(
                                  doc: visible[v],
                                  isDark: isDark,
                                  interactive: _open,
                                  onTap: () => widget.onOpenDoc(visible[v]),
                                ),
                              ),

                          // Dropping sheet while a new document is added.
                          if (_dropping)
                            Positioned(
                              left: 34,
                              top: _headroom + 96 - 58,
                              width: _sheetW,
                              height: _sheetH,
                              child: TweenAnimationBuilder<double>(
                                duration: const Duration(milliseconds: 650),
                                curve: Curves.easeOutCubic,
                                tween: Tween(begin: 0, end: 1),
                                builder: (context, t, child) {
                                  return Opacity(
                                    opacity: t.clamp(0, 1),
                                    child: Transform.translate(
                                      offset: Offset(0, -190 * (1 - t)),
                                      child: Transform.rotate(
                                        angle: -0.12 * (1 - t),
                                        alignment: Alignment.bottomCenter,
                                        child: child,
                                      ),
                                    ),
                                  );
                                },
                                child: _FolderSheet(
                                  doc: null,
                                  isDark: isDark,
                                  interactive: false,
                                  onTap: null,
                                ),
                              ),
                            ),

                          // Layer 3: frosted glass front, bottom hinge.
                          Positioned(
                            left: 0,
                            top: _headroom + _frontTop,
                            width: _baseW,
                            height: _frontH,
                            child: AnimatedBuilder(
                              animation: _bumpCtrl,
                              builder: (context, child) {
                                return Transform(
                                  alignment: Alignment.bottomCenter,
                                  transform: Matrix4.diagonal3Values(
                                    _bumpScaleX.value,
                                    _bumpScaleY.value,
                                    1.0,
                                  ),
                                  child: child,
                                );
                              },
                              child: TweenAnimationBuilder<double>(
                                duration: Duration(
                                  milliseconds: reduceMotion ? 0 : 520,
                                ),
                                curve: Curves.easeOutBack,
                                tween: Tween(end: hingeDeg * math.pi / 180),
                                builder: (context, rad, child) {
                                  return Transform(
                                    alignment: Alignment.bottomCenter,
                                    transform: Matrix4.identity()
                                      ..setEntry(3, 2, 0.0013)
                                      ..rotateX(rad),
                                    child: child,
                                  );
                                },
                                child: GestureDetector(
                                  onTap: _toggleOpen,
                                  onTapDown: (_) =>
                                      setState(() => _pressed = true),
                                  onTapUp: (_) =>
                                      setState(() => _pressed = false),
                                  onTapCancel: () =>
                                      setState(() => _pressed = false),
                                  behavior: HitTestBehavior.opaque,
                                  child: ClipPath(
                                    clipper: const _FrontFolderClipper(),
                                    // Fake frosted glass (stage-1 perf fix):
                                    // no BackdropFilter — the translucent
                                    // gradient below carries the milky read
                                    // without sampling the background every
                                    // scroll frame. Gradient alphas raised
                                    // slightly to compensate for lost blur.
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              stops: const [0.0, 0.44, 1.0],
                                              colors: isDark
                                                  ? const [
                                                      Color(0x52121214),
                                                      Color(0xC20E0E10),
                                                      Color(0xF008080A),
                                                    ]
                                                  : const [
                                                      Color(0x4DFFFFFF),
                                                      Color(0xA6FFFFFF),
                                                      Color(0xEDFCFCFC),
                                                    ],
                                            ),
                                          ),
                                        ),
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: RadialGradient(
                                              center: Alignment(
                                                _pointer.dx * 0.7,
                                                -0.4 + _pointer.dy * 0.5,
                                              ),
                                              radius: 0.9,
                                              colors: [
                                                Colors.white.withValues(
                                                  alpha: isDark ? 0.14 : 0.42,
                                                ),
                                                Colors.transparent,
                                              ],
                                            ),
                                          ),
                                        ),
                                        CustomPaint(
                                          painter: _RimPainter(
                                            pathBuilder: _buildFrontPath,
                                            color: Colors.white.withValues(
                                              alpha: isDark ? 0.28 : 0.72,
                                            ),
                                            strokeWidth: 2.0,
                                          ),
                                        ),
                                        _buildLabel(ink, inkSoft, metaLine),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // «همه اسناد» when more docs than visible sheets.
                          if (_open && widget.docs.length > _maxVisible)
                            Positioned(
                              left: 10,
                              top: 8,
                              child: Material(
                                color:
                                    (isDark
                                            ? const Color(0xFF1C1C20)
                                            : Colors.white)
                                        .withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(999),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: widget.onShowAll,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      'همه اسناد (${Fa.digits(widget.docs.length)})',
                                      style: TextStyle(
                                        fontFamily: 'Lalezar',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: ink,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                          // Keycaps, mirrored to bottom-left for RTL:
                          // + adds a document, … renames/deletes.
                          Positioned(
                            left: 22,
                            bottom: 22,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _KeycapButton(
                                  isDark: isDark,
                                  solid: true,
                                  tooltip:
                                      'سند جدید در پوشه ${widget.folder.name}',
                                  onTap: () => _handleAdd(reduceMotion),
                                  child: HugeIcon(
                                    icon: HugeIcons.strokeRoundedPlusSign,
                                    size: 28,
                                    color: isDark
                                        ? const Color(0xFF111113)
                                        : Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                PopupMenuButton<String>(
                                  tooltip:
                                      'گزینه‌های پوشه ${widget.folder.name}',
                                  offset: const Offset(0, -120),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  onSelected: (value) {
                                    if (value == 'rename') {
                                      widget.onRename();
                                    } else if (value == 'delete') {
                                      widget.onDelete();
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem<String>(
                                      value: 'rename',
                                      child: Text('تغییر نام پوشه'),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'delete',
                                      child: Text(
                                        'حذف پوشه',
                                        style: TextStyle(
                                          color: Color(0xFFD92D20),
                                        ),
                                      ),
                                    ),
                                  ],
                                  child: _KeycapButton(
                                    isDark: isDark,
                                    solid: false,
                                    child: HugeIcon(
                                      icon:
                                          HugeIcons.strokeRoundedMoreHorizontal,
                                      size: 28,
                                      color: isDark
                                          ? const Color(0xFFF5F5F7)
                                          : const Color(0xFF111113),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _sheetPositioned({
    required Key key,
    required int index,
    required int count,
    required double lift,
    required double spread,
    required double fanDeg,
    required double stackStep,
    required bool reduceMotion,
    required Widget child,
    int jitterSeed = 0,
  }) {
    final slot = _fanSlot(index, count);
    final depth = count - 1 - index;
    final jitter = _seededJitter(jitterSeed + index);
    final dx = jitter.dx + slot * spread;
    final dy = lift - depth * stackStep;
    final angle = (jitter.dy + slot * fanDeg) * math.pi / 180;
    return AnimatedPositioned(
      key: key,
      duration: Duration(milliseconds: reduceMotion ? 0 : 550),
      curve: Curves.easeOutBack,
      left: 34 + dx,
      top: _headroom + 96 + dy,
      width: _sheetW,
      height: _sheetH,
      child: AnimatedRotation(
        duration: Duration(milliseconds: reduceMotion ? 0 : 520),
        curve: Curves.easeOutBack,
        turns: angle / (2 * math.pi),
        alignment: Alignment.bottomCenter,
        child: child,
      ),
    );
  }

  /// Label mirrored to bottom-right for Persian RTL.
  Widget _buildLabel(Color ink, Color inkSoft, String metaLine) {
    return Positioned(
      right: 28,
      bottom: 32,
      width: 150,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.folder.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Lalezar',
              fontSize: 18,
              fontWeight: FontWeight.w500,
              height: 1.15,
              color: ink,
            ),
          ),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.35),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            ),
            child: Text(
              metaLine,
              key: ValueKey(metaLine),
              style: TextStyle(
                fontFamily: 'Lalezar',
                fontSize: 12,
                color: inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KeycapButton extends StatelessWidget {
  const _KeycapButton({
    required this.isDark,
    required this.solid,
    required this.child,
    this.onTap,
    this.tooltip,
  });

  final bool isDark;
  final bool solid;
  final Widget child;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: solid
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? const [Colors.white, Color(0xFFD2D2D6)]
                    : const [Color(0xFF3A3A3F), Color(0xFF050506)],
              )
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? const [Color(0x29FFFFFF), Color(0x10FFFFFF)]
                    : const [Color(0xEBFFFFFF), Color(0xD1E2E2E6)],
              ),
        border: Border.all(
          color: solid
              ? Colors.black.withValues(alpha: isDark ? 0.3 : 0.75)
              : (isDark ? Colors.white24 : Colors.black12),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: solid ? 0.38 : 0.18),
            blurRadius: solid ? 18 : 12,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Center(child: child),
    );

    final wrapped = onTap == null
        ? box
        : Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: box,
            ),
          );

    return tooltip == null
        ? wrapped
        : Tooltip(message: tooltip!, child: wrapped);
  }
}

/// One document sheet: real title + word count, paper lines when blank.
class _FolderSheet extends StatelessWidget {
  const _FolderSheet({
    required this.doc,
    required this.isDark,
    required this.interactive,
    required this.onTap,
  });

  final WordDocumentModel? doc;
  final bool isDark;
  final bool interactive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textColor = isDark
        ? const Color(0xFFFAFAFA)
        : const Color(0xFF18181B);
    return IgnorePointer(
      ignoring: !interactive,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.22),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: isDark
                          ? const [Color(0xFF2C2C30), Color(0xFF1C1C1F)]
                          : const [Colors.white, Color(0xFFF2F2F0)],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  top: 40,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _paperLine(0.86, 9, strong: true),
                      const SizedBox(height: 11),
                      _paperLine(0.92, 5),
                      const SizedBox(height: 9),
                      _paperLine(0.64, 5),
                      const SizedBox(height: 9),
                      _paperLine(0.88, 5),
                      const SizedBox(height: 9),
                      _paperLine(0.42, 5),
                    ],
                  ),
                ),
                if (doc != null)
                  Positioned(
                    left: 14,
                    right: 14,
                    top: 11,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            doc!.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Lalezar',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${Fa.digits(doc!.wordCount)} واژه',
                          style: TextStyle(
                            fontFamily: 'Lalezar',
                            fontSize: 10,
                            color: textColor.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _paperLine(double factor, double height, {bool strong = false}) {
    return FractionallySizedBox(
      widthFactor: factor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(3),
          color: (isDark ? Colors.white : const Color(0xFF18181B)).withValues(
            alpha: strong ? 0.15 : 0.08,
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// Folder geometry & procedural liquid art (exact paths/palettes from code)
// ============================================================================

Path _buildBackPath(Size size) {
  final w = size.width;
  final h = size.height;
  return Path()
    ..moveTo(0, 56)
    ..arcToPoint(const Offset(22, 34), radius: const Radius.circular(22))
    ..lineTo(146, 34)
    ..cubicTo(170, 34, 172, 0, 198, 0)
    ..lineTo(w - 22, 0)
    ..arcToPoint(Offset(w, 22), radius: const Radius.circular(22))
    ..lineTo(w, h - 22)
    ..arcToPoint(Offset(w - 22, h), radius: const Radius.circular(22))
    ..lineTo(22, h)
    ..arcToPoint(Offset(0, h - 22), radius: const Radius.circular(22))
    ..close();
}

Path _buildFrontPath(Size size) {
  final w = size.width;
  final h = size.height;
  return Path()
    ..moveTo(0, 22)
    ..arcToPoint(const Offset(22, 0), radius: const Radius.circular(22))
    ..lineTo(118, 0)
    ..cubicTo(144, 0, 146, 32, 172, 32)
    ..lineTo(w - 22, 32)
    ..arcToPoint(Offset(w, 54), radius: const Radius.circular(22))
    ..lineTo(w, h - 22)
    ..arcToPoint(Offset(w - 22, h), radius: const Radius.circular(22))
    ..lineTo(22, h)
    ..arcToPoint(Offset(0, h - 22), radius: const Radius.circular(22))
    ..close();
}

class _BackFolderClipper extends CustomClipper<Path> {
  const _BackFolderClipper();
  @override
  Path getClip(Size size) => _buildBackPath(size);
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _FrontFolderClipper extends CustomClipper<Path> {
  const _FrontFolderClipper();
  @override
  Path getClip(Size size) => _buildFrontPath(size);
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _RimPainter extends CustomPainter {
  const _RimPainter({
    required this.pathBuilder,
    required this.color,
    required this.strokeWidth,
  });

  final Path Function(Size) pathBuilder;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = color;
    canvas.drawPath(pathBuilder(size), paint);
  }

  @override
  bool shouldRepaint(covariant _RimPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

class _LiquidArtPainter extends CustomPainter {
  const _LiquidArtPainter({required this.preset, required this.seed});

  final _FolderArt preset;
  final int seed;

  static const Map<_FolderArt, List<Color>> _palettes = {
    _FolderArt.aurora: [
      Color(0xFFF4EFE9),
      Color(0xFFE9C2B8),
      Color(0xFFC2433F),
      Color(0xFF2A1E2A),
      Color(0xFF22395E),
      Color(0xFF6F97C2),
      Color(0xFFE5EDF4),
    ],
    _FolderArt.ember: [
      Color(0xFF07090C),
      Color(0xFF16252C),
      Color(0xFF3D5F68),
      Color(0xFFA3201A),
      Color(0xFFEF4A2B),
      Color(0xFFFF8A5C),
    ],
    _FolderArt.dusk: [
      Color(0xFF120C18),
      Color(0xFF3E2850),
      Color(0xFF8F6C9C),
      Color(0xFFB3502F),
      Color(0xFFEAB08A),
      Color(0xFFFBE7D2),
    ],
    _FolderArt.glacier: [
      Color(0xFFF7F8FA),
      Color(0xFFD9E2EA),
      Color(0xFF9FB4C7),
      Color(0xFFE8EDF2),
      Color(0xFFFFFFFF),
    ],
    _FolderArt.verdant: [
      Color(0xFF070B08),
      Color(0xFF173024),
      Color(0xFF4F7A5A),
      Color(0xFFA7843A),
      Color(0xFFE9CF87),
      Color(0xFFFBF3D6),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final colors = _palettes[preset]!;
    final rect = Offset.zero & size;
    final rng = math.Random(seed);

    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(-0.8 + rng.nextDouble() * 0.4, -1),
        end: const Alignment(0.8, 1),
        colors: colors,
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    for (int i = 0; i < 6; i++) {
      final cx = rng.nextDouble() * size.width;
      final cy = rng.nextDouble() * size.height;
      final r = size.shortestSide * (0.45 + rng.nextDouble() * 0.45);
      final c = colors[(i + seed.abs()) % colors.length];
      final blob = Paint()
        ..shader = RadialGradient(
          colors: [c.withValues(alpha: 0.72), c.withValues(alpha: 0.0)],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r));
      canvas.drawCircle(Offset(cx, cy), r, blob);
    }

    final gloss = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x2EFFFFFF), Colors.transparent, Color(0x14FFFFFF)],
      ).createShader(rect);
    canvas.drawRect(rect, gloss);
  }

  @override
  bool shouldRepaint(covariant _LiquidArtPainter oldDelegate) =>
      oldDelegate.preset != preset || oldDelegate.seed != seed;
}

/// Folder Hero flight (card → folder contents sheet; folders have no
/// separate page in this app): transparent Material, fitted child.
Widget _folderFlightShuttle(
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
  return Material(
    type: MaterialType.transparency,
    child: FittedBox(fit: BoxFit.contain, child: hero.child),
  );
}
