import 'dart:async';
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
import 'glass_folders.dart';
import 'recent_list.dart';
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

/// Which dock destination matches the current scroll position. Only the
/// two scroll destinations can be active; the middle three are actions.
enum _DockSection { home, templates, none }

class _HomePageState extends State<HomePage> {
  RecentFilter _filter = RecentFilter.all;
  RecentSort _sort = RecentSort.newest;
  String _query = '';

  /// Document whose swipe actions are open (only one at a time).
  String? _openRowId;
  final _searchController = TextEditingController();
  final _animatedIds = <String>{};

  // Dock scroll destinations. The dock listens to these notifiers only, so
  // scrolling never rebuilds the whole page.
  final _scrollController = ScrollController();
  final _templatesKey = GlobalKey();
  final _activeSection = ValueNotifier<_DockSection>(_DockSection.home);
  final _dockCompact = ValueNotifier<bool>(false);
  double? _templatesOffset;
  double _lastOffset = 0;
  double _scrollDelta = 0;
  Timer? _expandTimer;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _captureTemplatesOffset(),
    );
  }

  @override
  void dispose() {
    _expandTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _activeSection.dispose();
    _dockCompact.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Remembers where the templates section sits in scroll coordinates, so
  /// the dock can scroll to it even after the sliver unmounts far down.
  void _captureTemplatesOffset() {
    final ctx = _templatesKey.currentContext;
    if (ctx == null || !_scrollController.hasClients) return;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final dy = box.localToGlobal(Offset.zero).dy;
    final viewportTop = MediaQuery.paddingOf(context).top;
    _templatesOffset = _scrollController.offset + dy - viewportTop - 8;
    _updateActiveSection();
  }

  void _updateActiveSection() {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset;
    final target = _templatesOffset;
    final section = switch (target) {
      null => _DockSection.home,
      _ when offset > target + 280 => _DockSection.none,
      _ when offset >= target - 150 => _DockSection.templates,
      _ => _DockSection.home,
    };
    if (_activeSection.value != section) _activeSection.value = section;
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    _expandTimer?.cancel();
    final offset = _scrollController.offset;
    final delta = offset - _lastOffset;
    _lastOffset = offset;
    _captureTemplatesOffset();
    // Compact while scrolling down, expand on the way up or near the top.
    if (offset < 48) {
      _scrollDelta = 0;
      _dockCompact.value = false;
    } else {
      _scrollDelta += delta;
      if (_scrollDelta > 28) {
        _scrollDelta = 0;
        _dockCompact.value = true;
      } else if (_scrollDelta < -28) {
        _scrollDelta = 0;
        _dockCompact.value = false;
      }
    }
  }

  void _onScrollEnd() {
    // A stopped scroll brings the full dock back after a short pause.
    _expandTimer?.cancel();
    _expandTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) _dockCompact.value = false;
    });
  }

  void _scrollDockTo(double target, _DockSection section) {
    if (!_scrollController.hasClients) return;
    _activeSection.value = section;
    _dockCompact.value = false;
    final clamped = target.clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      _scrollController.jumpTo(clamped);
    } else {
      _scrollController.animateTo(
        clamped,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _dockHome() => _scrollDockTo(0, _DockSection.home);

  void _dockTemplates() {
    _captureTemplatesOffset();
    _scrollDockTo(_templatesOffset ?? 360, _DockSection.templates);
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
            NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is ScrollUpdateNotification &&
                    notification.dragDetails != null &&
                    _openRowId != null) {
                  setState(() => _openRowId = null);
                }
                if (notification is ScrollEndNotification &&
                    notification.depth == 0) {
                  _onScrollEnd();
                }
                return false;
              },
              child: CustomScrollView(
                controller: _scrollController,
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
                      // Extra top room: the hero microphone stands proud
                      // of its card and must not clip into the greeting.
                      padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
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
                      key: _templatesKey,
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
                  // Clearance so content never hides under the dock
                  // (bar + raised microphone orb).
                  const SliverToBoxAdapter(child: SizedBox(height: 132)),
                ],
              ),
            ),
            // «در حال حذف کردن فایل…» bar, above the floating navbar.
            BlocBuilder<LibraryCubit, LibraryState>(
              buildWhen: (a, b) => a.pendingDelete != b.pendingDelete,
              builder: (context, state) {
                final pending = state.pendingDelete;
                if (pending == null) return const SizedBox.shrink();
                return Positioned(
                  left: 16,
                  right: 16,
                  // Above the dock and its raised microphone orb.
                  bottom: 124 + MediaQuery.paddingOf(context).bottom,
                  child: PendingDeleteBar(
                    key: ValueKey(pending.document.id),
                    title: pending.document.title,
                    grace: context.read<LibraryCubit>().deleteGrace,
                    onUndo: () => context.read<LibraryCubit>().undoDelete(),
                  ),
                );
              },
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 12 + MediaQuery.paddingOf(context).bottom,
              child: _HomeDock(
                activeSection: _activeSection,
                compact: _dockCompact,
                onHome: _dockHome,
                onNew: () => _newDocument(context),
                onVoice: () => _voiceDocument(context),
                onOpen: () => _openWordFile(context),
                onTemplates: _dockTemplates,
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
              SizedBox(height: 10),
              _SkeletonCard(),
              SizedBox(height: 10),
              _SkeletonCard(),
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
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: _StaggerIn(
                  index: i,
                  animate: animate,
                  child: RecentDocRow(
                    key: ValueKey(doc.id),
                    doc: doc,
                    folderName: state.folderName(doc.folderId),
                    open: _openRowId == doc.id,
                    onOpenChanged: (open) =>
                        setState(() => _openRowId = open ? doc.id : null),
                    onTap: () {
                      if (_openRowId != null) {
                        setState(() => _openRowId = null);
                      } else {
                        _openEditor(context, doc);
                      }
                    },
                    onEdit: () => _openEditor(context, doc),
                    onPreview: () => showDocPreviewSheet(
                      context,
                      doc: doc,
                      folderName: state.folderName(doc.folderId),
                      onEdit: () => _openEditor(context, doc),
                    ),
                    onRename: () => _rename(context, doc),
                    onMove: () => showMoveToFolderSheet(context, doc: doc),
                    onDelete: () =>
                        context.read<LibraryCubit>().requestDelete(doc),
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

/// Emerald dictation hero — the product's main action. Amir's 3D
/// DataDate microphone photo sits on the left, proud of the card's top
/// edge (the sliver above reserves the space so nothing clips it);
/// title, subtitle and the start button stay on the right in RTL.
class _VoiceHero extends StatelessWidget {
  const _VoiceHero({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.goldDark : AppColors.goldLight;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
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
                  colors: [
                    Color(0xFF0A6350),
                    AppColors.emerald,
                    Color(0xFF04382B),
                  ],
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
                              'ساخت ورد صوتی',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Lalezar',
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
                                fontFamily: 'Lalezar',
                                fontSize: 13,
                                height: 1.6,
                                color: AppColors.onEmerald.withValues(
                                  alpha: 0.85,
                                ),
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
                                      fontFamily: 'Lalezar',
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
                      // Reserved zone for the microphone photo on the left,
                      // so text and button never slide under it.
                      const SizedBox(width: 88),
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
        ),
        // Microphone photo: left side, top proud of the card by 20.
        Positioned(
          left: 8,
          top: -20,
          child: IgnorePointer(
            child: Image.asset(
              'assets/images/mic_datadate.png',
              height: 150,
              fit: BoxFit.contain,
              semanticLabel: 'میکروفون دیتادیت',
            ),
          ),
        ),
      ],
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
                        fontFamily: 'Lalezar',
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
                  fontFamily: 'Lalezar',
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
                  fontFamily: 'Lalezar',
                  fontSize: 13.5,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
              style: const TextStyle(fontFamily: 'Lalezar', fontSize: 14),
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
                fontFamily: 'Lalezar',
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

/// Floating home dock — «مینیمال سفید» concept chosen by Amir
/// (2027-01-01): a matte white bar with very round corners and a soft
/// shadow over the cream/gold background; no glass blur, so scrolling
/// stays light. Five symmetric RTL destinations: خانه and قالب‌ها scroll
/// the home list, سند جدید / بازکردن are actions and the centre
/// microphone is a solid emerald circle with a fine gold ring, proud of
/// the bar. The active destination is an elongated solid emerald capsule
/// with white icon + label inside; the rest are gray icon over label.
/// Dark theme keeps the same structure on a matte smoked-emerald bar
/// with cream icons/text and a brighter emerald active capsule. While
/// scrolling down the dock compacts slightly (transform/opacity only)
/// and returns on the way up or after the scroll stops;
/// disableAnimations keeps it still.
class _HomeDock extends StatelessWidget {
  const _HomeDock({
    required this.activeSection,
    required this.compact,
    required this.onHome,
    required this.onNew,
    required this.onVoice,
    required this.onOpen,
    required this.onTemplates,
  });

  final ValueNotifier<_DockSection> activeSection;
  final ValueNotifier<bool> compact;
  final VoidCallback onHome;
  final VoidCallback onNew;
  final VoidCallback onVoice;
  final VoidCallback onOpen;
  final VoidCallback onTemplates;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final gold = isDark ? AppColors.goldDark : AppColors.goldLight;
    final gray = isDark
        ? AppColors.onEmerald.withValues(alpha: 0.78)
        : const Color(0xFF6B7280);
    return ValueListenableBuilder<bool>(
      valueListenable: compact,
      builder: (context, isCompact, child) {
        final shrunk = isCompact && !reduceMotion;
        return AnimatedSlide(
          offset: Offset(0, shrunk ? 0.10 : 0),
          duration: Duration(milliseconds: reduceMotion ? 0 : 240),
          curve: Curves.easeOutCubic,
          child: AnimatedScale(
            scale: shrunk ? 0.93 : 1,
            alignment: Alignment.bottomCenter,
            duration: Duration(milliseconds: reduceMotion ? 0 : 240),
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: shrunk ? 0.88 : 1,
              duration: Duration(milliseconds: reduceMotion ? 0 : 240),
              child: child,
            ),
          ),
        );
      },
      child: RepaintBoundary(
        child: ValueListenableBuilder<_DockSection>(
          valueListenable: activeSection,
          builder: (context, active, _) => Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF10281F) : Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : gold.withValues(alpha: 0.28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.50 : 0.13,
                      ),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                // RTL row: first item sits at the right.
                child: Row(
                  children: [
                    Expanded(
                      child: _DockItem(
                        icon: HugeIcons.strokeRoundedHome01,
                        label: 'خانه',
                        active: active == _DockSection.home,
                        onTap: onHome,
                      ),
                    ),
                    Expanded(
                      child: _DockItem(
                        icon: HugeIcons.strokeRoundedFileAdd,
                        label: 'سند جدید',
                        active: false,
                        onTap: onNew,
                      ),
                    ),
                    // Centre slot: label under the raised microphone; the
                    // whole slot also starts dictation.
                    Expanded(
                      child: _JellyPress(
                        onTap: onVoice,
                        pressedScale: 0.94,
                        child: SizedBox(
                          height: 64,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                'دیکته',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: gray,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _DockItem(
                        icon: HugeIcons.strokeRoundedFolderOpen,
                        label: 'بازکردن',
                        active: false,
                        onTap: onOpen,
                      ),
                    ),
                    Expanded(
                      child: _DockItem(
                        icon: HugeIcons.strokeRoundedGridView,
                        label: 'قالب‌ها',
                        active: active == _DockSection.templates,
                        onTap: onTemplates,
                      ),
                    ),
                  ],
                ),
              ),
              // Solid emerald microphone circle with a fine gold ring,
              // proud of the bar's top edge.
              Positioned(
                bottom: 44,
                child: _JellyPress(
                  onTap: onVoice,
                  child: Semantics(
                    button: true,
                    label: 'شروع دیکته صوتی',
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.emerald,
                        border: Border.all(color: gold, width: 1.6),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.emerald.withValues(alpha: 0.40),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedMic01,
                          color: Colors.white,
                          size: 27,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Short jelly press: quick squash with a springy return.
class _JellyPress extends StatefulWidget {
  const _JellyPress({
    required this.child,
    required this.onTap,
    this.pressedScale = 0.9,
  });

  final Widget child;
  final VoidCallback onTap;
  final double pressedScale;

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
        scale: (_down && !reduceMotion) ? widget.pressedScale : 1,
        duration: Duration(milliseconds: _down ? 90 : 260),
        curve: _down ? Curves.easeOut : Curves.elasticOut,
        child: widget.child,
      ),
    );
  }
}

/// One dock destination. Inactive: gray HugeIcon over a Persian label.
/// Active: an elongated solid emerald capsule with white label + icon
/// side by side, like the chosen concept. Touch target is the full
/// slot (64 high).
class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final List<List<dynamic>> icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final gray = isDark
        ? AppColors.onEmerald.withValues(alpha: 0.78)
        : const Color(0xFF6B7280);
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: _JellyPress(
        onTap: onTap,
        pressedScale: 0.94,
        child: SizedBox(
          height: 64,
          child: Center(
            child: AnimatedContainer(
              duration: Duration(milliseconds: reduceMotion ? 0 : 240),
              curve: Curves.easeOutCubic,
              height: active ? 52 : 64,
              margin: EdgeInsets.symmetric(horizontal: active ? 2 : 0),
              padding: EdgeInsets.symmetric(horizontal: active ? 6 : 0),
              decoration: BoxDecoration(
                color: active
                    ? (isDark ? const Color(0xFF0E7A5F) : AppColors.emerald)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: AppColors.emerald.withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : null,
              ),
              child: active
                  // RTL row: label at the right, icon to its left.
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Lalezar',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        HugeIcon(icon: icon, size: 20, color: Colors.white),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        HugeIcon(icon: icon, size: 23, color: gray),
                        const SizedBox(height: 3),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Lalezar',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: gray,
                          ),
                        ),
                      ],
                    ),
            ),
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
/// Soft skeleton placeholder while the library loads (static, no blur).
class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = isDark ? const Color(0xFF172E25) : Colors.white;
    final bar = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.07);
    Widget line(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bar,
        borderRadius: BorderRadius.circular(999),
      ),
    );
    return Container(
      height: RecentDocRow.rowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: bar, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [line(170, 15), const SizedBox(height: 8), line(220, 11)],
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
