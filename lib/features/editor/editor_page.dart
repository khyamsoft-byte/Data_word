import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart' hide EditorState;
import 'package:hugeicons/hugeicons.dart';

import '../../core/app_theme.dart';
import '../../core/document_model.dart';
import '../../core/glass.dart';
import '../../core/persian.dart';
import '../dictation/dictation_cubit.dart';
import '../dictation/model_manager.dart';
import '../dictation/tinyasr_engine.dart';
import '../export/export_service.dart';
import '../library/library_cubit.dart';
import 'editor_cubit.dart';
import 'format_toolbar.dart';
import 'quill_bridge.dart';

class EditorPage extends StatelessWidget {
  const EditorPage({
    super.key,
    required this.document,
    this.startDictation = false,
  });

  final WordDocumentModel document;
  final bool startDictation;

  @override
  Widget build(BuildContext context) {
    final store = context.read<LibraryCubit>().store;
    return BlocProvider(
      create: (_) => EditorCubit(store, document),
      child: _EditorView(startDictation: startDictation),
    );
  }
}

class _EditorView extends StatefulWidget {
  const _EditorView({required this.startDictation});

  final bool startDictation;

  @override
  State<_EditorView> createState() => _EditorViewState();
}

class _EditorViewState extends State<_EditorView> {
  late final QuillController _controller;
  late final DictationCubit _dictation;
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final doc = context.read<EditorCubit>().state.document;
    _controller = QuillController(
      document: QuillBridge.toQuillDocument(doc),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _controller.addListener(_onChanged);
    _dictation = DictationCubit(
      engine: createTinyAsrEngine(),
      modelManager: ModelManager(),
      onFinalText: _insertDictatedText,
    );
    _dictation.probe();
    if (widget.startDictation) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showDictation());
    }
  }

  void _onChanged() {
    if (!mounted) return;
    context.read<EditorCubit>().onBlocksChanged(
      QuillBridge.fromQuillDocument(_controller.document),
    );
  }

  void _insertDictatedText(String text) {
    final selection = _controller.selection;
    final index = selection.isValid
        ? selection.start
        : _controller.document.length - 1;
    final length = selection.isValid ? selection.end - selection.start : 0;
    _controller.replaceText(
      index,
      length,
      text,
      TextSelection.collapsed(offset: index + text.length),
    );
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    _dictation.close();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _export({required bool pdf, required bool share}) async {
    final cubit = context.read<EditorCubit>();
    await cubit.saveNow();
    try {
      if (share) {
        await ExportService.share(cubit.state.document, pdf: pdf);
      } else {
        final path = await ExportService.saveToFile(
          cubit.state.document,
          pdf: pdf,
        );
        _snack('فایل ذخیره شد: $path');
      }
    } on StateError catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('ساختن خروجی ممکن نشد.');
    }
  }

  Future<void> _printPreview() async {
    final cubit = context.read<EditorCubit>();
    await cubit.saveNow();
    try {
      await ExportService.printPreview(cubit.state.document);
    } catch (_) {
      _snack('پیش‌نمایش چاپ ممکن نشد.');
    }
  }

  void _showDictation() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: _dictation,
        child: _DictationSheet(onImportAudio: _importAudio),
      ),
    );
  }

  Future<void> _importAudio() async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
    final path = files.isEmpty ? null : files.first.path;
    if (path == null) return;
    await _dictation.transcribeAudioFile(path);
  }

  void _showPageSetup() {
    final cubit = context.read<EditorCubit>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          BlocProvider.value(value: cubit, child: const _PageSetupSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: BlocBuilder<EditorCubit, EditorState>(
          buildWhen: (a, b) => a.document.title != b.document.title,
          builder: (context, state) => Text(
            state.document.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'تنظیم صفحه',
            icon: HugeIcon(
              icon: HugeIcons.strokeRoundedLayout01,
              color: theme.colorScheme.onSurface,
            ),
            onPressed: _showPageSetup,
          ),
          PopupMenuButton<String>(
            tooltip: 'خروجی و اشتراک‌گذاری',
            icon: HugeIcon(
              icon: HugeIcons.strokeRoundedShare01,
              color: theme.colorScheme.onSurface,
            ),
            onSelected: (value) {
              switch (value) {
                case 'docx-save':
                  _export(pdf: false, share: false);
                case 'docx-share':
                  _export(pdf: false, share: true);
                case 'pdf-save':
                  _export(pdf: true, share: false);
                case 'pdf-share':
                  _export(pdf: true, share: true);
                case 'print':
                  _printPreview();
                case 'rename':
                  _rename();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'docx-save',
                child: Text('ذخیره Word ‏(docx.)'),
              ),
              PopupMenuItem(
                value: 'docx-share',
                child: Text('اشتراک‌گذاری Word'),
              ),
              PopupMenuItem(value: 'pdf-save', child: Text('ذخیره PDF')),
              PopupMenuItem(
                value: 'pdf-share',
                child: Text('اشتراک‌گذاری PDF'),
              ),
              PopupMenuItem(value: 'print', child: Text('پیش‌نمایش و چاپ')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'rename', child: Text('تغییر نام سند')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: FormatToolbar(controller: _controller),
          ),
          Expanded(
            child: BlocBuilder<EditorCubit, EditorState>(
              buildWhen: (a, b) =>
                  a.document.page != b.document.page || a.zoom != b.zoom,
              builder: (context, state) => _PageView(
                controller: _controller,
                focusNode: _focusNode,
                scrollController: _scrollController,
                page: state.document.page,
                zoom: state.zoom,
              ),
            ),
          ),
          _StatusBar(
            onZoomOut: () {
              final cubit = context.read<EditorCubit>();
              cubit.setZoom(cubit.state.zoom - 0.1);
            },
            onZoomIn: () {
              final cubit = context.read<EditorCubit>();
              cubit.setZoom(cubit.state.zoom + 0.1);
            },
          ),
        ],
      ),
      floatingActionButton: BlocBuilder<DictationCubit, DictationState>(
        bloc: _dictation,
        builder: (context, state) => FloatingActionButton.large(
          tooltip: 'تایپ صوتی فارسی',
          backgroundColor: state.listening
              ? AppColors.danger
              : AppColors.emerald,
          foregroundColor: AppColors.onEmerald,
          onPressed: _showDictation,
          child: HugeIcon(
            icon: state.listening
                ? HugeIcons.strokeRoundedStop
                : HugeIcons.strokeRoundedMic01,
            color: AppColors.onEmerald,
            size: 30,
          ),
        ),
      ),
    );
  }

  Future<void> _rename() async {
    final cubit = context.read<EditorCubit>();
    final controller = TextEditingController(text: cubit.state.document.title);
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
    if (title != null) cubit.setTitle(title);
  }
}

/// The white document page (white in both themes) sized from the page setup.
class _PageView extends StatelessWidget {
  const _PageView({
    required this.controller,
    required this.focusNode,
    required this.scrollController,
    required this.page,
    required this.zoom,
  });

  final QuillController controller;
  final FocusNode focusNode;
  final ScrollController scrollController;
  final PageSetup page;
  final double zoom;

  @override
  Widget build(BuildContext context) {
    final (wCm, hCm) = page.pageCm;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Fit page width to the screen, then apply user zoom.
        final fitScale = (constraints.maxWidth - 24) / (wCm * 37.8);
        final scale = fitScale * zoom;
        final pageWidth = wCm * 37.8 * scale;
        final pageHeight = hCm * 37.8 * scale;
        final margin = page.marginCm * 37.8 * scale;
        return SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
          child: Center(
            child: Container(
              width: pageWidth,
              constraints: BoxConstraints(minHeight: pageHeight),
              decoration: BoxDecoration(
                color: AppColors.page,
                borderRadius: BorderRadius.circular(6),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 18,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              padding: EdgeInsets.fromLTRB(
                margin,
                margin * 0.8,
                margin,
                margin,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (page.headerText.trim().isNotEmpty) ...[
                    Text(
                      page.headerText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11,
                        color: AppColors.emerald,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  QuillEditor.basic(
                    controller: controller,
                    focusNode: focusNode,
                    config: QuillEditorConfig(
                      placeholder: 'اینجا بنویسید یا با میکروفون دیکته کنید…',
                      padding: EdgeInsets.zero,
                      customStyles: DefaultStyles(
                        paragraph: DefaultTextBlockStyle(
                          const TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14,
                            height: 1.5,
                            color: AppColors.pageText,
                          ),
                          const HorizontalSpacing(0, 0),
                          const VerticalSpacing(0, 8),
                          const VerticalSpacing(0, 0),
                          null,
                        ),
                        h1: DefaultTextBlockStyle(
                          const TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            height: 1.4,
                            color: AppColors.emerald,
                          ),
                          const HorizontalSpacing(0, 0),
                          const VerticalSpacing(10, 8),
                          const VerticalSpacing(0, 0),
                          null,
                        ),
                        h2: DefaultTextBlockStyle(
                          const TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                            color: AppColors.emerald,
                          ),
                          const HorizontalSpacing(0, 0),
                          const VerticalSpacing(8, 6),
                          const VerticalSpacing(0, 0),
                          null,
                        ),
                        h3: DefaultTextBlockStyle(
                          const TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                            color: AppColors.emerald,
                          ),
                          const HorizontalSpacing(0, 0),
                          const VerticalSpacing(8, 6),
                          const VerticalSpacing(0, 0),
                          null,
                        ),
                        quote: DefaultTextBlockStyle(
                          const TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14,
                            fontStyle: FontStyle.italic,
                            height: 1.6,
                            color: AppColors.emerald,
                          ),
                          const HorizontalSpacing(16, 0),
                          const VerticalSpacing(6, 8),
                          const VerticalSpacing(0, 0),
                          const BoxDecoration(
                            border: Border(
                              right: BorderSide(
                                color: AppColors.goldLight,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                        placeHolder: DefaultTextBlockStyle(
                          const TextStyle(
                            fontFamily: 'Vazirmatn',
                            fontSize: 14,
                            height: 1.5,
                            color: Colors.black38,
                          ),
                          const HorizontalSpacing(0, 0),
                          const VerticalSpacing(0, 8),
                          const VerticalSpacing(0, 0),
                          null,
                        ),
                      ),
                    ),
                  ),
                  if (page.footerText.trim().isNotEmpty ||
                      page.showPageNumber) ...[
                    const SizedBox(height: 18),
                    Text(
                      [
                        if (page.footerText.trim().isNotEmpty) page.footerText,
                        if (page.showPageNumber) 'صفحه ۱',
                      ].join('  |  '),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 10,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.onZoomOut, required this.onZoomIn});

  final VoidCallback onZoomOut;
  final VoidCallback onZoomIn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<EditorCubit, EditorState>(
      builder: (context, state) {
        final saveLabel = switch (state.saveStatus) {
          SaveStatus.saved => 'ذخیره شد',
          SaveStatus.saving => 'در حال ذخیره…',
          SaveStatus.unsaved => 'تغییر ذخیره‌نشده',
          SaveStatus.error => 'خطای ذخیره',
        };
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 10),
          child: Row(
            children: [
              HugeIcon(
                icon: state.saveStatus == SaveStatus.saved
                    ? HugeIcons.strokeRoundedCheckmarkCircle01
                    : HugeIcons.strokeRoundedFloppyDisk,
                size: 17,
                color: state.saveStatus == SaveStatus.error
                    ? AppColors.danger
                    : AppColors.emerald,
              ),
              const SizedBox(width: 6),
              Text(saveLabel, style: theme.textTheme.bodySmall),
              const SizedBox(width: 14),
              Text(
                '${Fa.digits(state.wordCount)} کلمه • ${Fa.digits(state.pageCount)} صفحه • ${state.document.page.size.label}',
                style: theme.textTheme.bodySmall,
              ),
              const Spacer(),
              IconButton(
                tooltip: 'کوچک‌نمایی',
                visualDensity: VisualDensity.compact,
                icon: HugeIcon(
                  icon: HugeIcons.strokeRoundedZoomOutArea,
                  color: theme.colorScheme.onSurface,
                  size: 20,
                ),
                onPressed: onZoomOut,
              ),
              Text(
                '${Fa.digits((state.zoom * 100).round())}٪',
                style: theme.textTheme.bodySmall,
              ),
              IconButton(
                tooltip: 'بزرگ‌نمایی',
                visualDensity: VisualDensity.compact,
                icon: HugeIcon(
                  icon: HugeIcons.strokeRoundedZoomInArea,
                  color: theme.colorScheme.onSurface,
                  size: 20,
                ),
                onPressed: onZoomIn,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PageSetupSheet extends StatelessWidget {
  const _PageSetupSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 12,
      ),
      child: GlassSurface(
        borderRadius: 24,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: BlocBuilder<EditorCubit, EditorState>(
          builder: (context, state) {
            final page = state.document.page;
            final cubit = context.read<EditorCubit>();
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'تنظیم صفحه',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<PageSizeKind>(
                    segments: const [
                      ButtonSegment(value: PageSizeKind.a4, label: Text('A4')),
                      ButtonSegment(value: PageSizeKind.a5, label: Text('A5')),
                      ButtonSegment(
                        value: PageSizeKind.letter,
                        label: Text('Letter'),
                      ),
                    ],
                    selected: {page.size},
                    onSelectionChanged: (s) =>
                        cubit.setPageSetup(page.copyWith(size: s.first)),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('عمودی')),
                      ButtonSegment(value: true, label: Text('افقی')),
                    ],
                    selected: {page.landscape},
                    onSelectionChanged: (s) =>
                        cubit.setPageSetup(page.copyWith(landscape: s.first)),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'حاشیه صفحه: ${Fa.digits(page.marginCm.toStringAsFixed(1))} سانتی‌متر',
                  ),
                  Slider(
                    value: page.marginCm,
                    min: 0.5,
                    max: 4,
                    divisions: 14,
                    onChanged: (v) =>
                        cubit.setPageSetup(page.copyWith(marginCm: v)),
                  ),
                  TextFormField(
                    initialValue: page.headerText,
                    decoration: const InputDecoration(labelText: 'سربرگ'),
                    onChanged: (v) =>
                        cubit.setPageSetup(page.copyWith(headerText: v)),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: page.footerText,
                    decoration: const InputDecoration(labelText: 'پاصفحه'),
                    onChanged: (v) =>
                        cubit.setPageSetup(page.copyWith(footerText: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('شماره صفحه خودکار'),
                    value: page.showPageNumber,
                    onChanged: (v) =>
                        cubit.setPageSetup(page.copyWith(showPageNumber: v)),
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

class _DictationSheet extends StatelessWidget {
  const _DictationSheet({required this.onImportAudio});

  final Future<void> Function() onImportAudio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: GlassSurface(
        borderRadius: 24,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: BlocBuilder<DictationCubit, DictationState>(
          builder: (context, state) {
            final cubit = context.read<DictationCubit>();
            final ready = state.engineInfo?.ready ?? false;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedAiVoice,
                      color: AppColors.emerald,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'تایپ صوتی فارسی',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  state.listening
                      ? 'در حال شنیدن… بگویید «نقطه»، «ویرگول»، «خط جدید» یا «پاراگراف جدید».'
                      : 'صدا روی خود گوشی و بدون اینترنت به متن تبدیل می‌شود.',
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.7),
                ),
                if (state.partialText.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(state.partialText),
                  ),
                ],
                if (state.messageFa != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    state.messageFa!,
                    style: TextStyle(
                      color: state.phase == DictationPhase.error
                          ? AppColors.danger
                          : theme.colorScheme.onSurfaceVariant,
                      height: 1.7,
                    ),
                  ),
                ],
                if (state.phase == DictationPhase.downloading) ...[
                  const SizedBox(height: 14),
                  LinearProgressIndicator(value: state.downloadProgress),
                  const SizedBox(height: 6),
                  Text(
                    'در حال دانلود مدل فارسی… ${Fa.digits((state.downloadProgress * 100).round())}٪',
                  ),
                ],
                const SizedBox(height: 16),
                if (state.listening)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                    ),
                    onPressed: cubit.stopListening,
                    icon: const HugeIcon(
                      icon: HugeIcons.strokeRoundedStop,
                      color: AppColors.onEmerald,
                    ),
                    label: const Text('پایان و درج متن'),
                  )
                else if (ready)
                  FilledButton.icon(
                    onPressed: cubit.startListening,
                    icon: const HugeIcon(
                      icon: HugeIcons.strokeRoundedMic01,
                      color: AppColors.onEmerald,
                    ),
                    label: const Text('شروع دیکته'),
                  )
                else if (state.engineInfo?.status == EngineStatus.modelMissing)
                  FilledButton.icon(
                    onPressed: state.phase == DictationPhase.downloading
                        ? null
                        : cubit.downloadModel,
                    icon: const HugeIcon(
                      icon: HugeIcons.strokeRoundedDownload01,
                      color: AppColors.onEmerald,
                    ),
                    label: const Text('دانلود مدل فارسی (حدود ۳۴ مگابایت)'),
                  ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: ready ? onImportAudio : null,
                  icon: HugeIcon(
                    icon: HugeIcons.strokeRoundedFileImport,
                    color: theme.colorScheme.onSurface,
                  ),
                  label: const Text('تبدیل فایل صوتی به متن'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
