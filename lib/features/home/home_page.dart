import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/app_theme.dart';
import '../../core/motion/data_word_animated_widgets.dart';
import '../../core/motion/data_word_motion.dart';
import '../../core/motion/data_word_page_transitions.dart';
import '../../core/document_model.dart';
import '../../core/persian.dart';
import '../editor/editor_page.dart';
import '../export/docx_codec.dart';
import '../library/library_cubit.dart';
import '../settings/settings_cubit.dart';
import '../templates/document_templates.dart';
import 'create_document_sheet.dart';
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
      DataWordPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: library,
          child: EditorPage(document: doc, startDictation: startDictation),
        ),
      ),
    );
    await library.load();
  }

  /// «ساخت سند»: first the subject/folder sheet, then the editor.
  Future<void> _newDocument(BuildContext context) async {
    final choice = await showCreateDocumentSheet(context);
    if (choice == null || !context.mounted) return;
    final doc = await context.read<LibraryCubit>().createBlank(
      title: choice.title,
      folderId: choice.folderId,
    );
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
    // Same sheet, but the folder stays the one the user is inside.
    final choice = await showCreateDocumentSheet(
      context,
      preselectedFolder: folder,
    );
    if (choice == null || !context.mounted) return;
    final doc = await context.read<LibraryCubit>().createBlankInFolder(
      folder.id,
      title: choice.title,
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
                      // Extra top room: the hero microphone stands proud
                      // of its card and must not clip into the header.
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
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
          Image.asset(
            'assets/images/data_word_icon.webp',
            width: 44,
            height: 44,
            fit: BoxFit.contain,
            semanticLabel: 'آیکون دیتا ورد',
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
      height: 118,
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
          imageAsset: 'assets/images/empty_documents.webp',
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
                    imageAsset: 'assets/images/empty_documents.webp',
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
                child: DataWordEntrance(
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
class _VoiceHero extends StatefulWidget {
  const _VoiceHero({required this.onStart});

  final VoidCallback onStart;

  @override
  State<_VoiceHero> createState() => _VoiceHeroState();
}

class _VoiceHeroState extends State<_VoiceHero> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = AppColors.gold(isDark);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Highlighted hero box in Amir's kit style: gold rim, soft
        // shadow and a press spring. Fake glass since the stage-1 perf
        // fix: an emerald gradient carries the look with no shader or
        // backdrop sampling while the home page scrolls.
        GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) {
            setState(() => _pressed = false);
            widget.onStart();
          },
          onTapCancel: () => setState(() => _pressed = false),
          child: AnimatedScale(
            scale: (_pressed && !reduceMotion) ? 0.972 : 1.0,
            duration: reduceMotion ? Duration.zero : DataWordMotion.instant,
            curve: Curves.easeOutCubic,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                // Emerald glass read without the shader: lighter
                // specular top-left falling to deep emerald, matching
                // the old alpha-0.86 glass over the cream background.
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF14624A),
                    AppColors.emerald,
                    Color(0xFF043C2D),
                  ],
                  stops: [0, 0.45, 1],
                ),
                border: Border.all(
                  color: gold.withValues(alpha: 0.72),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? Colors.black : AppColors.emerald)
                        .withValues(alpha: isDark ? 0.34 : 0.14),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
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
                            // Highlighted liquid-glass pill: the raised
                            // glass look is faked with a
                            // translucent cream/gold gradient, a bright
                            // specular top highlight, a gold rim and a
                            // soft gold glow — no second shader layer.
                            Semantics(
                              button: true,
                              label: 'شروع دیکته',
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 44,
                                  minWidth: 104,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      AppColors.onEmerald.withValues(
                                        alpha: 0.42,
                                      ),
                                      gold.withValues(alpha: 0.34),
                                      AppColors.emerald.withValues(alpha: 0.38),
                                    ],
                                    stops: const [0, 0.45, 1],
                                  ),
                                  border: Border.all(
                                    color: gold.withValues(alpha: 0.9),
                                    width: 1.4,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: gold.withValues(alpha: 0.45),
                                      blurRadius: 18,
                                      spreadRadius: -2,
                                      offset: const Offset(0, 6),
                                    ),
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.22,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: Stack(
                                    children: [
                                      // Specular highlight along the top
                                      // edge, like light on raised glass.
                                      Positioned(
                                        top: 2,
                                        left: 14,
                                        right: 14,
                                        height: 12,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [
                                                Colors.white.withValues(
                                                  alpha: 0.55,
                                                ),
                                                Colors.white.withValues(
                                                  alpha: 0,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 22,
                                          vertical: 9,
                                        ),
                                        child: Text(
                                          'شروع',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontFamily: 'Lalezar',
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.onEmerald,
                                            shadows: [
                                              Shadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.35,
                                                ),
                                                blurRadius: 6,
                                                offset: const Offset(0, 1),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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
            child: Hero(
              tag: 'mic-hero',
              flightShuttleBuilder: _micFlightShuttle,
              child: Image.asset(
                'assets/images/mic_datadate.webp',
                height: 150,
                fit: BoxFit.contain,
                semanticLabel: 'میکروفون دیتادیت',
              ),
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
    return DataWordPressScale(
      child: Material(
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
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.template, required this.onTap});

  final DocumentTemplate template;
  final VoidCallback onTap;

  /// Amir's 3D template artwork (2027-01-01), transparent WebP.
  String? get _imageAsset => switch (template.id) {
    'official-letter' => 'assets/images/templates/template_letter.webp',
    'meeting-minutes' => 'assets/images/templates/template_minutes.webp',
    'contract' => 'assets/images/templates/template_contract.webp',
    'resume' => 'assets/images/templates/template_resume.webp',
    _ => null,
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
    return DataWordPressScale(
      child: Material(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            width: 156,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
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
                if (_imageAsset != null)
                  Image.asset(
                    _imageAsset!,
                    width: 56,
                    height: 56,
                    fit: BoxFit.contain,
                    // Decode at display size so the horizontal scroll
                    // never janks on the full 384px artwork.
                    cacheWidth: 168,
                    cacheHeight: 168,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => HugeIcon(
                      icon: HugeIcons.strokeRoundedDoc01,
                      size: 40,
                      color: isDark ? AppColors.onEmerald : AppColors.emerald,
                    ),
                  )
                else
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedDoc01,
                    size: 40,
                    color: isDark ? AppColors.onEmerald : AppColors.emerald,
                  ),
                const SizedBox(height: 4),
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
      ),
    );
  }
}

/// Document search with a gentle focus scale and gold shadow, wired
/// to the same real title+body search. Fake glass since the stage-1
/// perf fix: translucent gradient fill, border and top highlight
/// instead of the package's shader surface, so scrolling the home
/// page never samples the background behind the field. The clear
/// button calls onClear, which clears controller and query together.
class _SearchField extends StatefulWidget {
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
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final gold = AppColors.gold(isDark);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Focus(
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: AnimatedScale(
        scale: (_focused && !reduceMotion) ? 1.015 : 1.0,
        duration: reduceMotion ? Duration.zero : DataWordMotion.fast,
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : DataWordMotion.fast,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            // In-place gold halo on focus (search has no separate
            // results page, so no fake Hero flight).
            border: Border.all(
              color: gold.withValues(alpha: _focused ? 0.85 : 0),
              width: 1.4,
            ),
            boxShadow: _focused
                ? [
                    BoxShadow(
                      color: gold.withValues(alpha: isDark ? 0.24 : 0.20),
                      blurRadius: 22,
                      spreadRadius: -2,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : const [],
          ),
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? [
                        AppColors.darkSurface.withValues(alpha: 0.82),
                        AppColors.darkSurface.withValues(alpha: 0.58),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.82),
                        Colors.white.withValues(alpha: 0.58),
                      ],
              ),
              border: Border.all(
                color: gold.withValues(alpha: isDark ? 0.4 : 0.45),
              ),
            ),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16),
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedSearch01,
                    size: 21,
                    color: isDark ? gold : AppColors.emerald,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: widget.controller,
                    onChanged: widget.onChanged,
                    textDirection: TextDirection.rtl,
                    cursorColor: isDark ? gold : AppColors.emerald,
                    style: TextStyle(
                      fontFamily: 'Lalezar',
                      fontSize: 14,
                      color: theme.colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'جست‌وجو در عنوان و متن سندها…',
                      hintStyle: TextStyle(
                        fontFamily: 'Lalezar',
                        fontSize: 13.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                if (widget.query.isNotEmpty)
                  Semantics(
                    button: true,
                    label: 'پاک‌کردن جست‌وجو',
                    child: IconButton(
                      onPressed: widget.onClear,
                      tooltip: 'پاک‌کردن جست‌وجو',
                      icon: HugeIcon(
                        icon: HugeIcons.strokeRoundedCancel01,
                        size: 20,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  const SizedBox(width: 16),
              ],
            ),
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

/// Floating liquid-glass navbar from Amir's kit (2027-01-01), replacing
/// the matte-white dock: the package's GlassTabBar.bottom with the real
/// destinations خانه / سند جدید / بازکردن / قالب‌ها and dictation as the
/// separate extra microphone button. خانه and قالب‌ها scroll the home
/// list and carry the active lens by scroll position; the two middle
/// tabs and the microphone are actions. Standard quality only — the
/// lightweight shader tier that is also the web/PWA fallback — so
/// scrolling stays smooth. While scrolling down the bar compacts
/// slightly (transform/opacity only) and returns on the way up or after
/// the scroll stops; disableAnimations keeps it still. The pending
/// delete bar sits above this bar.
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
    final gold = AppColors.gold(isDark);
    final inactive = isDark
        ? AppColors.onEmerald.withValues(alpha: 0.78)
        : const Color(0xFF5B6B62);
    final active = isDark ? gold : AppColors.emerald;

    GlassTab tab(List<List<dynamic>> icon, String label) => GlassTab(
      icon: HugeIcon(icon: icon, size: 23, color: inactive),
      activeIcon: HugeIcon(icon: icon, size: 23, color: active),
      label: label,
      semanticLabel: label,
      glowColor: gold.withValues(alpha: 0.45),
    );

    return ValueListenableBuilder<bool>(
      valueListenable: compact,
      builder: (context, isCompact, child) {
        final shrunk = isCompact && !reduceMotion;
        return AnimatedSlide(
          offset: Offset(0, shrunk ? 0.10 : 0),
          duration: reduceMotion ? Duration.zero : DataWordMotion.fast,
          curve: Curves.easeOutCubic,
          child: AnimatedScale(
            scale: shrunk ? 0.93 : 1,
            alignment: Alignment.bottomCenter,
            duration: reduceMotion ? Duration.zero : DataWordMotion.fast,
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: shrunk ? 0.88 : 1,
              duration: reduceMotion ? Duration.zero : DataWordMotion.fast,
              child: child,
            ),
          ),
        );
      },
      child: RepaintBoundary(
        child: ValueListenableBuilder<_DockSection>(
          valueListenable: activeSection,
          builder: (context, section, _) => GlassTabBar.bottom(
            // RTL row: خانه at the right, قالب‌ها next to the microphone.
            tabs: [
              tab(HugeIcons.strokeRoundedHome01, 'خانه'),
              tab(HugeIcons.strokeRoundedFileAdd, 'سند جدید'),
              tab(HugeIcons.strokeRoundedFolderOpen, 'بازکردن'),
              tab(HugeIcons.strokeRoundedGridView, 'قالب‌ها'),
            ],
            selectedIndex: section == _DockSection.templates ? 3 : 0,
            // Below the templates section neither scroll destination is
            // active, so the lens hides instead of lying.
            showIndicator: section != _DockSection.none,
            onTabSelected: (index) {
              DataWordHaptics.tab();
              switch (index) {
                case 0:
                  onHome();
                case 1:
                  onNew();
                case 2:
                  onOpen();
                default:
                  onTemplates();
              }
            },
            extraButton: GlassTabBarExtraButton(
              icon: HugeIcon(
                icon: HugeIcons.strokeRoundedMic01,
                size: 27,
                color: isDark ? gold : AppColors.emerald,
              ),
              label: 'دیکته',
              placement: GlassExtraButtonPlacement.left,
              onTap: () {
                DataWordHaptics.tab();
                onVoice();
              },
            ),
            quality: GlassQuality.standard,
            horizontalPadding: 0,
            verticalPadding: 0,
            barHeight: 64,
            spacing: 8,
            selectedIconColor: active,
            unselectedIconColor: inactive,
            selectedLabelColor: active,
            unselectedLabelColor: inactive,
            selectedLabelStyle: const TextStyle(
              fontFamily: 'Lalezar',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
            unselectedLabelStyle: const TextStyle(
              fontFamily: 'Lalezar',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
            indicatorColor: (isDark ? gold : AppColors.emerald).withValues(
              alpha: isDark ? 0.22 : 0.14,
            ),
            interactionGlowColor: gold,
          ),
        ),
      ),
    );
  }
}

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
    this.imageAsset,
  });

  final List<List<dynamic>> icon;
  final String message;
  final List<_EmptyAction> actions;

  /// Amir's 3D empty-folder artwork for the no-documents state; when
  /// set it replaces the circled icon above the message.
  final String? imageAsset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        children: [
          if (imageAsset != null)
            Image.asset(
              imageAsset!,
              width: 132,
              height: 132,
              fit: BoxFit.contain,
              cacheWidth: 396,
              cacheHeight: 396,
              excludeFromSemantics: true,
            )
          else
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

/// Mic Hero flight: transparent Material, image fitted, no font jump.
Widget _micFlightShuttle(
  BuildContext context,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromContext,
  BuildContext toContext,
) {
  return Material(
    type: MaterialType.transparency,
    child: FittedBox(
      fit: BoxFit.contain,
      child: Image.asset('assets/images/mic_datadate.webp', height: 150),
    ),
  );
}
