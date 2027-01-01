import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/app_theme.dart';
import '../../core/document_model.dart';
import '../../core/persian.dart';
import '../editor/editor_page.dart';
import '../export/docx_codec.dart';
import '../library/library_cubit.dart';
import '../settings/settings_cubit.dart';
import '../templates/document_templates.dart';

enum _RecentFilter { all, today, week }

enum _RecentSort { newest, oldest, name }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  _RecentFilter _filter = _RecentFilter.all;
  _RecentSort _sort = _RecentSort.newest;

  bool _matchesFilter(WordDocumentModel doc) {
    final now = DateTime.now();
    return switch (_filter) {
      _RecentFilter.all => true,
      _RecentFilter.today =>
        doc.updatedAt.year == now.year &&
            doc.updatedAt.month == now.month &&
            doc.updatedAt.day == now.day,
      _RecentFilter.week => doc.updatedAt.isAfter(
        now.subtract(const Duration(days: 7)),
      ),
    };
  }

  List<WordDocumentModel> _visibleDocs(List<WordDocumentModel> docs) {
    final visible = docs.where(_matchesFilter).toList();
    switch (_sort) {
      case _RecentSort.newest:
        visible.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case _RecentSort.oldest:
        visible.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
      case _RecentSort.name:
        visible.sort((a, b) => a.title.compareTo(b.title));
    }
    return visible;
  }

  Future<void> _openEditor(
    BuildContext context,
    WordDocumentModel doc, {
    bool startDictation = false,
  }) async {
    final library = context.read<LibraryCubit>();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: library,
          child: EditorPage(document: doc, startDictation: startDictation),
        ),
      ),
    );
    await library.load();
  }

  Future<void> _newDocument(BuildContext context) async {
    final doc = await context.read<LibraryCubit>().createBlank();
    if (context.mounted) await _openEditor(context, doc);
  }

  Future<void> _voiceDocument(BuildContext context) async {
    final doc = await context.read<LibraryCubit>().createBlank();
    if (context.mounted) {
      await _openEditor(context, doc, startDictation: true);
    }
  }

  Future<void> _fromTemplate(
    BuildContext context,
    DocumentTemplate template,
  ) async {
    final doc = await context.read<LibraryCubit>().createFromTemplate(template);
    if (context.mounted) await _openEditor(context, doc);
  }

  Future<void> _openWordFile(BuildContext context) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['docx'],
    );
    if (files.isEmpty) return;
    final file = files.first;
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      if (context.mounted) _snack(context, 'خواندن فایل ممکن نشد.');
      return;
    }
    if (!context.mounted) return;
    try {
      // Original file is only read; editing happens on this working copy.
      final doc = DocxCodec.read(bytes, fileName: file.name);
      await context.read<LibraryCubit>().addImported(doc);
      if (context.mounted) await _openEditor(context, doc);
    } on FormatException catch (e) {
      if (context.mounted) _snack(context, e.message);
    } catch (_) {
      if (context.mounted) _snack(context, 'بازکردن فایل Word ممکن نشد.');
    }
  }

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.emerald,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const HugeIcon(
                        icon: HugeIcons.strokeRoundedDoc01,
                        color: AppColors.onEmerald,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'دیتا ورد',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppColors.onEmerald
                                  : AppColors.emerald,
                            ),
                          ),
                          Text(
                            'سلام، امروز چه چیزی دیکته می‌کنید؟',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: isDark ? 'تم روشن' : 'تم تیره',
                      onPressed: () =>
                          context.read<SettingsCubit>().toggleDark(!isDark),
                      icon: HugeIcon(
                        icon: isDark
                            ? HugeIcons.strokeRoundedSun01
                            : HugeIcons.strokeRoundedMoon01,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: _VoiceHero(onStart: () => _voiceDocument(context)),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: _SecondaryAction(
                        icon: HugeIcons.strokeRoundedFileAdd,
                        title: 'سند جدید',
                        subtitle: 'صفحه خالی A4',
                        onTap: () => _newDocument(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _SecondaryAction(
                        icon: HugeIcons.strokeRoundedFolderOpen,
                        title: 'بازکردن Word',
                        subtitle: 'فایل docx.',
                        onTap: () => _openWordFile(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
                child: Text(
                  'قالب‌های سریع',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.onEmerald : AppColors.emerald,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 46,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: documentTemplates.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, i) {
                    final template = documentTemplates[i];
                    return _TemplateChip(
                      template: template,
                      onTap: () => _fromTemplate(context, template),
                    );
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                child: Text(
                  'اسناد اخیر',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.onEmerald : AppColors.emerald,
                  ),
                ),
              ),
            ),
            BlocBuilder<LibraryCubit, LibraryState>(
              builder: (context, state) {
                if (state.status == LibraryStatus.loading) {
                  return const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  );
                }
                if (state.status == LibraryStatus.error) {
                  return SliverToBoxAdapter(
                    child: _EmptyState(
                      icon: HugeIcons.strokeRoundedCancelCircle,
                      message: state.errorMessage ?? 'خطایی رخ داد.',
                      actionLabel: 'تلاش دوباره',
                      onAction: () => context.read<LibraryCubit>().load(),
                    ),
                  );
                }
                if (state.documents.isEmpty) {
                  return SliverToBoxAdapter(
                    child: _EmptyState(
                      icon: HugeIcons.strokeRoundedNote01,
                      message: 'هنوز سندی ندارید.\nبا تایپ صوتی، یک قالب سریع یا سند جدید شروع کنید.',
                      actionLabel: 'شروع تایپ صوتی',
                      onAction: () => _voiceDocument(context),
                    ),
                  );
                }
                final now = DateTime.now();
                int countFor(_RecentFilter f) => state.documents.where((d) {
                  return switch (f) {
                    _RecentFilter.all => true,
                    _RecentFilter.today =>
                      d.updatedAt.year == now.year &&
                          d.updatedAt.month == now.month &&
                          d.updatedAt.day == now.day,
                    _RecentFilter.week => d.updatedAt.isAfter(
                      now.subtract(const Duration(days: 7)),
                    ),
                  };
                }).length;
                final visible = _visibleDocs(state.documents);
                return SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _FilterChip(
                              label:
                                  'همه (${Fa.digits(countFor(_RecentFilter.all))})',
                              selected: _filter == _RecentFilter.all,
                              onTap: () =>
                                  setState(() => _filter = _RecentFilter.all),
                            ),
                            _FilterChip(
                              label:
                                  'امروز (${Fa.digits(countFor(_RecentFilter.today))})',
                              selected: _filter == _RecentFilter.today,
                              onTap: () =>
                                  setState(() => _filter = _RecentFilter.today),
                            ),
                            _FilterChip(
                              label:
                                  'این هفته (${Fa.digits(countFor(_RecentFilter.week))})',
                              selected: _filter == _RecentFilter.week,
                              onTap: () =>
                                  setState(() => _filter = _RecentFilter.week),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                        child: Row(
                          children: [
                            _NewDocCapsule(onTap: () => _newDocument(context)),
                            const Spacer(),
                            _SortButton(
                              sort: _sort,
                              onChanged: (v) => setState(() => _sort = v),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (visible.isEmpty)
                      SliverToBoxAdapter(
                        child: _EmptyState(
                          icon: HugeIcons.strokeRoundedNote01,
                          message: 'در این بازه سندی نیست.',
                          actionLabel: 'نمایش همه اسناد',
                          onAction: () =>
                              setState(() => _filter = _RecentFilter.all),
                        ),
                      )
                    else
                      SliverList.builder(
                        itemCount: visible.length,
                        itemBuilder: (context, i) {
                          final doc = visible[i];
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                            child: _RecentCard(
                              doc: doc,
                              dark: i.isOdd,
                              onTap: () => _openEditor(context, doc),
                              onRename: () => _rename(context, doc),
                              onDelete: () =>
                                  context.read<LibraryCubit>().delete(doc.id),
                            ),
                          );
                        },
                      ),
                  ],
                );
              },
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ],
        ),
      ),
    );
  }

  Future<void> _rename(BuildContext context, WordDocumentModel doc) async {
    final controller = TextEditingController(text: doc.title);
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نام سند'),
        content: TextField(controller: controller, autofocus: true),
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
      ),
    );
    if (title != null && context.mounted) {
      await context.read<LibraryCubit>().rename(doc, title);
    }
  }
}

/// Emerald dictation hero — the product's main action.
class _VoiceHero extends StatelessWidget {
  const _VoiceHero({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.goldDark : AppColors.goldLight;
    return Material(
      color: AppColors.emerald,
      borderRadius: BorderRadius.circular(26),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onStart,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: gold.withValues(alpha: 0.55)),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF0A6350), AppColors.emerald, Color(0xFF04382B)],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'تایپ صوتی',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppColors.onEmerald,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'صحبت کنید، متن آماده تحویل بگیرید',
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14,
                            height: 1.7,
                            color: AppColors.onEmerald.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: gold.withValues(alpha: 0.8),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'شروع دیکته',
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontWeight: FontWeight.w700,
                                  color: gold,
                                ),
                              ),
                              const SizedBox(width: 6),
                              HugeIcon(
                                icon: HugeIcons.strokeRoundedArrowLeft01,
                                color: gold,
                                size: 17,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    width: 86,
                    height: 86,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.emerald,
                      border: Border.all(color: gold, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: gold.withValues(alpha: 0.35),
                          blurRadius: 22,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const HugeIcon(
                      icon: HugeIcons.strokeRoundedMic01,
                      color: AppColors.onEmerald,
                      size: 38,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Light decorative waveform: static bars, no animation cost.
              SizedBox(
                height: 26,
                child: CustomPaint(
                  painter: _WaveformPainter(
                    color: gold.withValues(alpha: 0.75),
                  ),
                  size: Size.infinite,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  const _WaveformPainter({required this.color});

  final Color color;

  static const _heights = [
    .25,
    .45,
    .3,
    .6,
    .4,
    .85,
    .5,
    .95,
    .55,
    .75,
    .35,
    .9,
    .5,
    .65,
    .3,
    1.0,
    .45,
    .7,
    .4,
    .8,
    .5,
    .6,
    .3,
    .9,
    .55,
    .75,
    .4,
    .65,
    .35,
    .5,
    .25,
    .45,
    .3,
    .55,
    .4,
    .35,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final step = size.width / _heights.length;
    for (var i = 0; i < _heights.length; i++) {
      final h = size.height * _heights[i];
      final x = step * i + step / 2;
      canvas.drawLine(
        Offset(x, (size.height - h) / 2),
        Offset(x, (size.height + h) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) => old.color != color;
}

class _SecondaryAction extends StatelessWidget {
  const _SecondaryAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final List<List<dynamic>> icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.darkSurface : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: (isDark ? AppColors.goldDark : AppColors.goldLight)
                  .withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              HugeIcon(
                icon: icon,
                color: isDark ? AppColors.goldDark : AppColors.emerald,
                size: 26,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TemplateChip extends StatelessWidget {
  const _TemplateChip({required this.template, required this.onTap});

  final DocumentTemplate template;
  final VoidCallback onTap;

  List<List<dynamic>> get _icon => switch (template.id) {
    'official-letter' => HugeIcons.strokeRoundedMail01,
    'meeting-minutes' => HugeIcons.strokeRoundedUserGroup,
    'contract' => HugeIcons.strokeRoundedBalanceScale,
    'resume' => HugeIcons.strokeRoundedBriefcase01,
    _ => HugeIcons.strokeRoundedDoc01,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.darkSurface : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: (isDark ? AppColors.goldDark : AppColors.goldLight)
                  .withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HugeIcon(
                icon: _icon,
                size: 20,
                color: isDark ? AppColors.goldDark : AppColors.emerald,
              ),
              const SizedBox(width: 8),
              Text(
                template.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: selected
          ? AppColors.emerald
          : (isDark ? AppColors.darkSurface : Colors.white),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? AppColors.emerald
                  : (isDark
                        ? AppColors.goldDark.withValues(alpha: 0.4)
                        : const Color(0xFFD8D5C9)),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Vazirmatn',
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? AppColors.onEmerald
                  : Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _NewDocCapsule extends StatelessWidget {
  const _NewDocCapsule({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.darkSurface : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isDark
                  ? AppColors.goldDark.withValues(alpha: 0.4)
                  : const Color(0xFFD8D5C9),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HugeIcon(
                icon: HugeIcons.strokeRoundedPencilEdit01,
                size: 19,
                color: isDark ? AppColors.goldDark : AppColors.emerald,
              ),
              const SizedBox(width: 8),
              const Text(
                'سند جدید',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SortButton extends StatelessWidget {
  const _SortButton({required this.sort, required this.onChanged});

  final _RecentSort sort;
  final ValueChanged<_RecentSort> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PopupMenuButton<_RecentSort>(
      tooltip: 'مرتب‌سازی',
      initialValue: sort,
      onSelected: onChanged,
      itemBuilder: (_) => const [
        PopupMenuItem(value: _RecentSort.newest, child: Text('جدیدترین')),
        PopupMenuItem(value: _RecentSort.oldest, child: Text('قدیمی‌ترین')),
        PopupMenuItem(value: _RecentSort.name, child: Text('نام سند')),
      ],
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : const Color(0xFFECECE9),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: HugeIcon(
            icon: HugeIcons.strokeRoundedSorting01,
            size: 21,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

/// Recent-document card in Amir's second reference style: large rounded
/// cards alternating light gray / very dark emerald, a curved notch strip
/// on top with a status pill (real edit date) and «آخرین ویرایش», a big
/// circle with the title's first letter, bold title, and a thin divider
/// carrying the real word count and page size. No fake progress.
class _RecentCard extends StatelessWidget {
  const _RecentCard({
    required this.doc,
    required this.dark,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  final WordDocumentModel doc;
  final bool dark;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  String get _statusLabel {
    final now = DateTime.now();
    final d = doc.updatedAt;
    if (d.year == now.year && d.month == now.month && d.day == now.day) {
      return 'امروز';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (d.year == yesterday.year &&
        d.month == yesterday.month &&
        d.day == yesterday.day) {
      return 'دیروز';
    }
    final (jy, jm, jd) = Fa.jalali(d);
    const months = [
      'فروردین',
      'اردیبهشت',
      'خرداد',
      'تیر',
      'مرداد',
      'شهریور',
      'مهر',
      'آبان',
      'آذر',
      'دی',
      'بهمن',
      'اسفند',
    ];
    return '${Fa.digits(jd)} ${months[jm - 1]} ${Fa.digits(jy)}';
  }

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    // Alternating card colours, readable in both themes.
    final cardColor = dark
        ? const Color(0xFF0D261D)
        : (isDarkTheme ? const Color(0xFF2A3B34) : const Color(0xFFE7E7E3));
    final stripColor = dark
        ? const Color(0xFFF1EDE0)
        : (isDarkTheme ? const Color(0xFF162E25) : const Color(0xFFF8F7F2));
    final textColor = (dark || isDarkTheme)
        ? AppColors.onEmerald
        : const Color(0xFF22251F);
    final mutedColor = dark
        ? const Color(0xFFA9BDB2)
        : (isDarkTheme ? const Color(0xFF9DB4A8) : const Color(0xFF7A7D76));
    final stripTextColor = dark ? const Color(0xFF4A4D45) : mutedColor;
    final pillBorder = dark
        ? AppColors.onEmerald.withValues(alpha: 0.55)
        : mutedColor.withValues(alpha: 0.55);
    final firstLetter = doc.title.trim().isEmpty
        ? 'س'
        : doc.title.trim().characters.first;

    return Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            children: [
              // Curved notch strip across the top.
              Positioned.fill(
                child: CustomPaint(
                  painter: _NotchStripPainter(color: stripColor),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 58,
                    child: Stack(
                      children: [
                        Positioned(
                          right: 16,
                          top: 14,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: pillBorder),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    HugeIcon(
                                      icon: HugeIcons.strokeRoundedClock01,
                                      size: 14,
                                      color: textColor,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      _statusLabel,
                                      style: TextStyle(
                                        fontFamily: 'Vazirmatn',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: dark
                                      ? AppColors.onEmerald
                                      : const Color(0xFF22251F),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: HugeIcon(
                                    icon: HugeIcons.strokeRoundedDoc01,
                                    size: 15,
                                    color: dark
                                        ? AppColors.emerald
                                        : AppColors.onEmerald,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 18,
                          top: 9,
                          child: Text(
                            'آخرین ویرایش • ${Fa.dateTimeLabel(doc.updatedAt)}',
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 11,
                              color: stripTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 62,
                              height: 62,
                              decoration: BoxDecoration(
                                color: dark
                                    ? AppColors.onEmerald
                                    : Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  firstLetter,
                                  style: const TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.emerald,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                doc.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Vazirmatn',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  height: 1.5,
                                  color: textColor,
                                ),
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'گزینه‌های سند',
                              icon: HugeIcon(
                                icon: HugeIcons.strokeRoundedMoreHorizontal,
                                color: mutedColor,
                              ),
                              onSelected: (value) {
                                if (value == 'delete') onDelete();
                                if (value == 'rename') onRename();
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Text('تغییر نام'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('حذف سند'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          height: 1.6,
                          decoration: BoxDecoration(
                            color: mutedColor.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              '${Fa.digits(doc.wordCount)} واژه',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                color: mutedColor,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Text(
                              'صفحه ${doc.page.size.label}',
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 12,
                                color: mutedColor,
                              ),
                            ),
                            if (doc.sourceFileName != null) ...[
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  'از ${doc.sourceFileName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 12,
                                    color: mutedColor,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints the curved notch strip: the status tab (right, RTL) drops lower,
/// the strip on the left sits higher, joined by a smooth curve — mirroring
/// Amir's reference card.
class _NotchStripPainter extends CustomPainter {
  const _NotchStripPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final w = size.width;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, 58)
      ..lineTo(w * 0.54, 58)
      ..quadraticBezierTo(w * 0.44, 58, w * 0.40, 34)
      ..lineTo(0, 34)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_NotchStripPainter old) => old.color != color;
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final List<List<dynamic>> icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 12, 36, 36),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (isDark ? AppColors.darkSurface : Colors.white),
              border: Border.all(
                color: (isDark ? AppColors.goldDark : AppColors.goldLight)
                    .withValues(alpha: 0.45),
              ),
            ),
            child: HugeIcon(
              icon: icon,
              size: 34,
              color: isDark ? AppColors.goldDark : AppColors.emerald,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.9,
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAction,
              icon: const HugeIcon(
                icon: HugeIcons.strokeRoundedMic01,
                color: AppColors.onEmerald,
                size: 20,
              ),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
