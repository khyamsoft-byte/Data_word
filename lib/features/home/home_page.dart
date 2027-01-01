import 'dart:typed_data';
import 'dart:ui' as ui;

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
import 'glass_folders.dart';
import 'recent_docs.dart';

/// Home / dashboard. Minimal professional direction: compact header with
/// today's Jalali date, a compact emerald dictation hero, continue-last
/// card, quick templates, searchable recents in Amir's alternating
/// gray/dark card style, and a floating action capsule at the bottom.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  RecentFilter _filter = RecentFilter.all;
  RecentSort _sort = RecentSort.newest;
  String _query = '';
  final _searchController = TextEditingController();
  final _animatedIds = <String>{};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  Future<void> _newInFolder(BuildContext context, DocumentFolder folder) async {
    final doc = await context.read<LibraryCubit>().createBlankInFolder(
      folder.id,
    );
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

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _header(context, isDark)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Text(
                      'سلام، امروز چه چیزی دیکته می‌کنید؟',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: _VoiceHero(onStart: () => _voiceDocument(context)),
                  ),
                ),
                // Continue-last-document (only when a real document exists).
                BlocBuilder<LibraryCubit, LibraryState>(
                  builder: (context, state) {
                    final latest = state.status == LibraryStatus.ready
                        ? latestDoc(state.documents)
                        : null;
                    if (latest == null) {
                      return const SliverToBoxAdapter(
                        child: SizedBox(height: 0),
                      );
                    }
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: _ContinueCard(
                          doc: latest,
                          onTap: () => _openEditor(context, latest),
                        ),
                      ),
                    );
                  },
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                    child: _sectionTitle(context, 'قالب‌های سریع'),
                  ),
                ),
                SliverToBoxAdapter(child: _templatesRow(context)),
                SliverToBoxAdapter(
                  child: FoldersSection(
                    onOpenDoc: (doc) => _openEditor(context, doc),
                    onNewInFolder: (folder) => _newInFolder(context, folder),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                    child: Row(
                      children: [
                        Expanded(child: _sectionTitle(context, 'اسناد اخیر')),
                        _SortButton(
                          sort: _sort,
                          onChanged: (v) => setState(() => _sort = v),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: _SearchField(
                      controller: _searchController,
                      query: _query,
                      onChanged: (v) => setState(() => _query = v),
                      onClear: _clearSearch,
                    ),
                  ),
                ),
                BlocBuilder<LibraryCubit, LibraryState>(
                  builder: (context, state) => _recentsSliver(context, state),
                ),
                // Clearance so content never hides under the floating bar.
                const SliverToBoxAdapter(child: SizedBox(height: 116)),
              ],
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 12 + MediaQuery.paddingOf(context).bottom,
              child: _FloatingActions(
                onNew: () => _newDocument(context),
                onVoice: () => _voiceDocument(context),
                onOpen: () => _openWordFile(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
        color: isDark ? AppColors.onEmerald : AppColors.emerald,
      ),
    );
  }

  Widget _header(BuildContext context, bool isDark) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.emerald,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const HugeIcon(
              icon: HugeIcons.strokeRoundedDoc01,
              color: AppColors.onEmerald,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'دیتا ورد',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isDark ? AppColors.onEmerald : AppColors.emerald,
                  ),
                ),
                Text(
                  Fa.todayLabel(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: isDark ? 'تم روشن' : 'تم تیره',
            child: Material(
              color: isDark ? AppColors.darkSurface : const Color(0xFFECECE9),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => context.read<SettingsCubit>().toggleDark(!isDark),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: HugeIcon(
                      icon: isDark
                          ? HugeIcons.strokeRoundedSun01
                          : HugeIcons.strokeRoundedMoon01,
                      size: 21,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _templatesRow(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fade = isDark ? AppColors.darkBackground : AppColors.cream;
    return SizedBox(
      height: 96,
      child: Stack(
        children: [
          ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: documentTemplates.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final template = documentTemplates[i];
              return _TemplateCard(
                template: template,
                onTap: () => _fromTemplate(context, template),
              );
            },
          ),
          // Soft fade on the trailing (left, RTL) edge.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 28,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [fade, fade.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recentsSliver(BuildContext context, LibraryState state) {
    if (state.status == LibraryStatus.loading) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              _SkeletonCard(),
              SizedBox(height: 12),
              _SkeletonCard(dark: true),
            ],
          ),
        ),
      );
    }
    if (state.status == LibraryStatus.error) {
      return SliverToBoxAdapter(
        child: _EmptyState(
          icon: HugeIcons.strokeRoundedCancelCircle,
          message: state.errorMessage ?? 'خطایی رخ داد.',
          actions: [
            _EmptyAction(
              label: 'تلاش دوباره',
              icon: HugeIcons.strokeRoundedRefresh,
              primary: true,
              onTap: () => context.read<LibraryCubit>().load(),
            ),
          ],
        ),
      );
    }
    if (state.documents.isEmpty) {
      return SliverToBoxAdapter(
        child: _EmptyState(
          icon: HugeIcons.strokeRoundedNote01,
          message: 'هنوز سندی ندارید.\nبا یکی از این راه‌ها شروع کنید:',
          actions: [
            _EmptyAction(
              label: 'دیکته کن',
              icon: HugeIcons.strokeRoundedMic01,
              primary: true,
              onTap: () => _voiceDocument(context),
            ),
            _EmptyAction(
              label: 'سند خالی',
              icon: HugeIcons.strokeRoundedFileAdd,
              onTap: () => _newDocument(context),
            ),
            _EmptyAction(
              label: 'فایل Word',
              icon: HugeIcons.strokeRoundedFolderOpen,
              onTap: () => _openWordFile(context),
            ),
          ],
        ),
      );
    }
    final now = DateTime.now();
    int countFor(RecentFilter f) =>
        state.documents.where((d) => docMatchesFilter(d, f, now)).length;
    final visible = visibleDocs(
      state.documents,
      query: _query,
      filter: _filter,
      sort: _sort,
      now: now,
    );
    final searching = _query.trim().isNotEmpty;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _FilterChip(
                  label: 'همه (${Fa.digits(countFor(RecentFilter.all))})',
                  selected: _filter == RecentFilter.all,
                  onTap: () => setState(() => _filter = RecentFilter.all),
                ),
                _FilterChip(
                  label: 'امروز (${Fa.digits(countFor(RecentFilter.today))})',
                  selected: _filter == RecentFilter.today,
                  onTap: () => setState(() => _filter = RecentFilter.today),
                ),
                _FilterChip(
                  label: 'این هفته (${Fa.digits(countFor(RecentFilter.week))})',
                  selected: _filter == RecentFilter.week,
                  onTap: () => setState(() => _filter = RecentFilter.week),
                ),
              ],
            ),
          ),
        ),
        if (visible.isEmpty)
          SliverToBoxAdapter(
            child: searching
                ? _EmptyState(
                    icon: HugeIcons.strokeRoundedSearch01,
                    message: 'نتیجه‌ای برای «${_query.trim()}» پیدا نشد.',
                    actions: [
                      _EmptyAction(
                        label: 'پاک‌کردن جست‌وجو',
                        icon: HugeIcons.strokeRoundedCancel01,
                        primary: true,
                        onTap: _clearSearch,
                      ),
                    ],
                  )
                : _EmptyState(
                    icon: HugeIcons.strokeRoundedNote01,
                    message: 'در این بازه سندی نیست.',
                    actions: [
                      _EmptyAction(
                        label: 'نمایش همه اسناد',
                        icon: HugeIcons.strokeRoundedDoc01,
                        primary: true,
                        onTap: () => setState(() => _filter = RecentFilter.all),
                      ),
                    ],
                  ),
          )
        else
          SliverList.builder(
            itemCount: visible.length,
            itemBuilder: (context, i) {
              final doc = visible[i];
              final animate = _animatedIds.add(doc.id);
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _StaggerIn(
                  index: i,
                  animate: animate,
                  child: _RecentCard(
                    doc: doc,
                    dark: i.isOdd,
                    folderName: state.folderName(doc.folderId),
                    onTap: () => _openEditor(context, doc),
                    onRename: () => _rename(context, doc),
                    onMove: () => showMoveToFolderSheet(context, doc: doc),
                    onDelete: () => context.read<LibraryCubit>().delete(doc.id),
                  ),
                ),
              );
            },
          ),
      ],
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

/// Compact emerald dictation hero — still the product's main action.
class _VoiceHero extends StatelessWidget {
  const _VoiceHero({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.goldDark : AppColors.goldLight;
    return Material(
      color: AppColors.emerald,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onStart,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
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
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.onEmerald,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'صحبت کنید، متن آماده تحویل بگیرید',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 13,
                            height: 1.6,
                            color: AppColors.onEmerald.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          constraints: const BoxConstraints(minHeight: 40),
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
                  const SizedBox(width: 12),
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.emerald,
                      border: Border.all(color: gold, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: gold.withValues(alpha: 0.35),
                          blurRadius: 18,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const HugeIcon(
                      icon: HugeIcons.strokeRoundedMic01,
                      color: AppColors.onEmerald,
                      size: 30,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Light decorative waveform: static bars, no animation cost.
              SizedBox(
                height: 18,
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

/// «ادامه آخرین سند» — opens the most recently edited real document.
class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.doc, required this.onTap});

  final WordDocumentModel doc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.darkSurface : Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: (isDark ? AppColors.goldDark : AppColors.goldLight)
                  .withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.emerald,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedPlay,
                    color: AppColors.onEmerald,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ادامه آخرین سند',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      doc.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'آخرین ویرایش • ${Fa.dateTimeLabel(doc.updatedAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              HugeIcon(
                icon: HugeIcons.strokeRoundedArrowLeft01,
                size: 20,
                color: isDark ? AppColors.goldDark : AppColors.emerald,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.template, required this.onTap});

  final DocumentTemplate template;
  final VoidCallback onTap;

  List<List<dynamic>> get _icon => switch (template.id) {
    'official-letter' => HugeIcons.strokeRoundedMail01,
    'meeting-minutes' => HugeIcons.strokeRoundedUserGroup,
    'contract' => HugeIcons.strokeRoundedBalanceScale,
    'resume' => HugeIcons.strokeRoundedBriefcase01,
    _ => HugeIcons.strokeRoundedDoc01,
  };

  String get _subtitle => switch (template.id) {
    'official-letter' => 'نامه رسمی با شماره و تاریخ',
    'meeting-minutes' => 'مصوبات و پیگیری جلسه',
    'contract' => 'ماده‌ها و تعهدهای طرفین',
    'resume' => 'سوابق کاری و مهارت‌ها',
    _ => template.subtitle,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: isDark ? AppColors.darkSurface : Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          width: 156,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: (isDark ? AppColors.goldDark : AppColors.goldLight)
                  .withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.emerald : const Color(0xFFE4EFE9),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: HugeIcon(
                    icon: _icon,
                    size: 20,
                    color: isDark ? AppColors.onEmerald : AppColors.emerald,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                template.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                _subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Soft capsule search over document titles and body text.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: (isDark ? AppColors.goldDark : AppColors.goldLight).withValues(
            alpha: 0.35,
          ),
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: 16),
          HugeIcon(
            icon: HugeIcons.strokeRoundedSearch01,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'جست‌وجو در عنوان و متن سندها…',
                hintStyle: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13.5,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
              style: const TextStyle(fontFamily: 'Vazirmatn', fontSize: 14),
            ),
          ),
          if (query.isNotEmpty)
            Semantics(
              button: true,
              label: 'پاک‌کردن جست‌وجو',
              child: IconButton(
                tooltip: 'پاک‌کردن جست‌وجو',
                onPressed: onClear,
                icon: HugeIcon(
                  icon: HugeIcons.strokeRoundedCancel01,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            const SizedBox(width: 12),
        ],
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
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected
            ? AppColors.emerald
            : (isDark ? AppColors.darkSurface : Colors.white),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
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
      ),
    );
  }
}

class _SortButton extends StatelessWidget {
  const _SortButton({required this.sort, required this.onChanged});

  final RecentSort sort;
  final ValueChanged<RecentSort> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: 'مرتب‌سازی اسناد',
      child: PopupMenuButton<RecentSort>(
        tooltip: 'مرتب‌سازی',
        initialValue: sort,
        onSelected: onChanged,
        itemBuilder: (_) => const [
          PopupMenuItem(value: RecentSort.newest, child: Text('جدیدترین')),
          PopupMenuItem(value: RecentSort.oldest, child: Text('قدیمی‌ترین')),
          PopupMenuItem(value: RecentSort.name, child: Text('نام سند')),
        ],
        child: Container(
          width: 48,
          height: 48,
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
      ),
    );
  }
}

/// Floating bottom action capsule — real liquid glass (Amir, 2027-01-01):
/// one BackdropFilter layer on this fixed bar only (never on the scrolling
/// list), crystal rim, top highlight, refraction-like gradient and a soft
/// shadow. The centre microphone is a raised emerald glass orb; the side
/// actions sit in transparent glass bubbles with readable labels. Dark
/// theme is smoked glass with cream text. Jelly press respects
/// disableAnimations.
class _FloatingActions extends StatelessWidget {
  const _FloatingActions({
    required this.onNew,
    required this.onVoice,
    required this.onOpen,
  });

  final VoidCallback onNew;
  final VoidCallback onVoice;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isDark
                        ? [
                            Colors.white.withValues(alpha: 0.20),
                            const Color(0xFF0C1F1A).withValues(alpha: 0.55),
                            const Color(0xFF081511).withValues(alpha: 0.78),
                          ]
                        : [
                            Colors.white.withValues(alpha: 0.62),
                            Colors.white.withValues(alpha: 0.38),
                            const Color(0xFFF7F1E3).withValues(alpha: 0.55),
                          ],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: isDark ? 0.38 : 0.85),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.45 : 0.16,
                      ),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    // Crystal top highlight.
                    Positioned(
                      top: 0,
                      left: 36,
                      right: 36,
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _FloatingAction(
                          icon: HugeIcons.strokeRoundedFileAdd,
                          label: 'سند جدید',
                          onTap: onNew,
                        ),
                        const SizedBox(width: 72),
                        _FloatingAction(
                          icon: HugeIcons.strokeRoundedFolderOpen,
                          label: 'بازکردن Word',
                          onTap: onOpen,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Raised emerald glass microphone orb, proud of the bar.
          Positioned(
            bottom: 26,
            child: _JellyPress(
              onTap: onVoice,
              child: Semantics(
                button: true,
                label: 'تایپ صوتی',
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      center: Alignment(-0.35, -0.45),
                      radius: 1.15,
                      colors: [
                        Color(0xFF2E8B6E),
                        AppColors.emerald,
                        Color(0xFF04382B),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.75),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.emerald.withValues(alpha: 0.45),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color:
                            (isDark ? AppColors.goldDark : AppColors.goldLight)
                                .withValues(alpha: 0.35),
                        blurRadius: 16,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        top: 8,
                        left: 14,
                        child: Container(
                          width: 20,
                          height: 10,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0.75),
                                Colors.white.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Center(
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedMic01,
                          color: AppColors.onEmerald,
                          size: 28,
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
    );
  }
}

/// Short jelly press: quick squash with a springy return.
class _JellyPress extends StatefulWidget {
  const _JellyPress({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_JellyPress> createState() => _JellyPressState();
}

class _JellyPressState extends State<_JellyPress> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: (_down && !reduceMotion) ? 0.9 : 1,
        duration: Duration(milliseconds: _down ? 90 : 260),
        curve: _down ? Curves.easeOut : Curves.elasticOut,
        child: widget.child,
      ),
    );
  }
}

class _FloatingAction extends StatelessWidget {
  const _FloatingAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Dark emerald/cream labels keep contrast on the glass.
    final fg = isDark ? AppColors.onEmerald : const Color(0xFF123B2D);
    return Semantics(
      button: true,
      label: label,
      child: _JellyPress(
        onTap: onTap,
        child: Container(
          width: 92,
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: Colors.white.withValues(alpha: isDark ? 0.10 : 0.34),
            border: Border.all(
              color: Colors.white.withValues(alpha: isDark ? 0.28 : 0.65),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              HugeIcon(icon: icon, size: 22, color: fg),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gentle one-time staggered entrance (transform/opacity only).
class _StaggerIn extends StatefulWidget {
  const _StaggerIn({
    required this.index,
    required this.animate,
    required this.child,
  });

  final int index;
  final bool animate;
  final Widget child;

  @override
  State<_StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<_StaggerIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      final delay = Duration(milliseconds: 40 * widget.index.clamp(0, 6));
      Future<void>.delayed(delay, () {
        if (mounted) _controller.forward();
      });
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(curved),
        child: widget.child,
      ),
    );
  }
}

/// Soft press feedback (tiny scale) around a tappable card.
class _PressScale extends StatefulWidget {
  const _PressScale({required this.child});

  final Widget child;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => setState(() => _down = true),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.985 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Recent-document card in Amir's second reference style, compacted:
/// alternating light gray / very dark emerald, curved notch strip with a
/// status pill (real edit date), big first-letter circle, bold title
/// (max two lines), one metadata line. No fake progress.
class _RecentCard extends StatelessWidget {
  const _RecentCard({
    required this.doc,
    required this.dark,
    required this.folderName,
    required this.onTap,
    required this.onRename,
    required this.onMove,
    required this.onDelete,
  });

  final WordDocumentModel doc;
  final bool dark;
  final String? folderName;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onMove;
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
    final cardColor = dark
        ? const Color(0xFF0D261D)
        : (isDarkTheme ? const Color(0xFF2A3B34) : const Color(0xFFE7E7E3));
    final stripColor = dark
        ? const Color(0xFFF1EDE0)
        : (isDarkTheme ? const Color(0xFF162E25) : const Color(0xFFF8F7F2));
    final textColor = (dark || isDarkTheme)
        ? AppColors.onEmerald
        : const Color(0xFF22251F);
    // Darkened for contrast on the light gray card.
    final mutedColor = dark
        ? const Color(0xFFB7C9BE)
        : (isDarkTheme ? const Color(0xFFAEC4B6) : const Color(0xFF5B5E55));
    final stripTextColor = dark ? const Color(0xFF43463D) : mutedColor;
    final pillBorder = dark
        ? AppColors.onEmerald.withValues(alpha: 0.55)
        : mutedColor.withValues(alpha: 0.55);
    final firstLetter = doc.title.trim().isEmpty
        ? 'س'
        : doc.title.trim().characters.first;
    final meta = [
      '${Fa.digits(doc.wordCount)} واژه',
      'صفحه ${doc.page.size.label}',
      if (folderName != null) 'پوشه $folderName',
      if (doc.sourceFileName != null) 'از ${doc.sourceFileName}',
    ].join('  •  ');

    return _PressScale(
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _NotchStripPainter(color: stripColor),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 48,
                      child: Stack(
                        children: [
                          Positioned(
                            right: 14,
                            top: 10,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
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
                                        size: 13,
                                        color: textColor,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _statusLabel,
                                        style: TextStyle(
                                          fontFamily: 'Vazirmatn',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: textColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: dark
                                        ? AppColors.onEmerald
                                        : const Color(0xFF22251F),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: HugeIcon(
                                      icon: HugeIcons.strokeRoundedDoc01,
                                      size: 13,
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
                            left: 16,
                            top: 6,
                            child: Text(
                              'آخرین ویرایش • ${Fa.dateTimeLabel(doc.updatedAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Vazirmatn',
                                fontSize: 10.5,
                                color: stripTextColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: dark
                                      ? AppColors.onEmerald
                                      : Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.06,
                                      ),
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
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.emerald,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  doc.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Vazirmatn',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    height: 1.5,
                                    color: textColor,
                                  ),
                                ),
                              ),
                              Semantics(
                                button: true,
                                label: 'گزینه‌های سند ${doc.title}',
                                child: PopupMenuButton<String>(
                                  tooltip: 'گزینه‌های سند',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  icon: HugeIcon(
                                    icon: HugeIcons.strokeRoundedMoreHorizontal,
                                    color: mutedColor,
                                  ),
                                  onSelected: (value) {
                                    if (value == 'delete') onDelete();
                                    if (value == 'rename') onRename();
                                    if (value == 'move') onMove();
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'rename',
                                      child: Text('تغییر نام'),
                                    ),
                                    PopupMenuItem(
                                      value: 'move',
                                      child: Text('انتقال به پوشه'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('حذف سند'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            height: 1.6,
                            decoration: BoxDecoration(
                              color: mutedColor.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Vazirmatn',
                              fontSize: 12,
                              color: mutedColor,
                            ),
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
      ),
    );
  }
}

/// Curved notch strip: status tab (right, RTL) drops lower, left strip
/// sits higher, joined by a smooth curve — mirroring Amir's reference.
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
      ..lineTo(w, 48)
      ..lineTo(w * 0.54, 48)
      ..quadraticBezierTo(w * 0.44, 48, w * 0.40, 28)
      ..lineTo(0, 28)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_NotchStripPainter old) => old.color != color;
}

/// Soft skeleton placeholder while the library loads (static, no blur).
class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({this.dark = false});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = dark
        ? const Color(0xFF0D261D)
        : (isDark ? const Color(0xFF2A3B34) : const Color(0xFFE7E7E3));
    final bar = (dark || isDark)
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.black.withValues(alpha: 0.08);
    Widget line(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bar,
        borderRadius: BorderRadius.circular(999),
      ),
    );
    return Container(
      height: 132,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          line(96, 22),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: bar, shape: BoxShape.circle),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    line(180, 16),
                    const SizedBox(height: 8),
                    line(120, 12),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyAction {
  const _EmptyAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final List<List<dynamic>> icon;
  final VoidCallback onTap;
  final bool primary;
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.message,
    required this.actions,
  });

  final List<List<dynamic>> icon;
  final String message;
  final List<_EmptyAction> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? AppColors.darkSurface : Colors.white,
              border: Border.all(
                color: (isDark ? AppColors.goldDark : AppColors.goldLight)
                    .withValues(alpha: 0.45),
              ),
            ),
            child: HugeIcon(
              icon: icon,
              size: 32,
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
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final action in actions)
                if (action.primary)
                  FilledButton.icon(
                    onPressed: action.onTap,
                    icon: HugeIcon(
                      icon: action.icon,
                      color: AppColors.onEmerald,
                      size: 19,
                    ),
                    label: Text(action.label),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: action.onTap,
                    icon: HugeIcon(
                      icon: action.icon,
                      size: 19,
                      color: isDark ? AppColors.goldDark : AppColors.emerald,
                    ),
                    label: Text(action.label),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}
