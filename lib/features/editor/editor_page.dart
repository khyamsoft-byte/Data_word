import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart' hide EditorState;
import 'package:hugeicons/hugeicons.dart';

import '../../core/app_theme.dart';
import '../../core/motion/data_word_animated_widgets.dart';
import '../../core/motion/data_word_motion.dart';
import '../../core/motion/data_word_page_transitions.dart';
import '../../core/document_model.dart';
import '../../core/persian.dart';
import '../dictation/dictation_cubit.dart';
import '../dictation/live_text.dart';
import '../dictation/model_manager.dart';
import '../dictation/tinyasr_engine.dart';
import '../export/export_service.dart';
import '../fonts/custom_fonts_cubit.dart';
import '../library/library_cubit.dart';
import 'editor_cubit.dart';
import 'format_toolbar.dart';
import 'quill_bridge.dart';
import 'soft_ui.dart';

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
    // Dictated paragraphs are justified («تراز دوطرفه») in the editor
    // and stay justified in DOCX (w:jc both) / PDF export.
    if (text.isNotEmpty) {
      _controller.formatText(
        index,
        text.length,
        Attribute.fromKeyValue('align', 'justify'),
      );
    }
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
    final customFontsCubit = context.read<CustomFontsCubit>();
    await cubit.saveNow();
    if (!mounted) return;
    try {
      final customFonts = customFontsCubit.state.bytesByName;
      if (share) {
        await ExportService.share(
          cubit.state.document,
          pdf: pdf,
          customFonts: customFonts,
        );
      } else {
        final path = await ExportService.saveToFile(
          cubit.state.document,
          pdf: pdf,
          customFonts: customFonts,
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
    final customFontsCubit = context.read<CustomFontsCubit>();
    await cubit.saveNow();
    if (!mounted) return;
    try {
      await ExportService.printPreview(
        cubit.state.document,
        customFonts: customFontsCubit.state.bytesByName,
      );
    } catch (_) {
      _snack('پیش‌نمایش چاپ ممکن نشد.');
    }
  }

  void _showDictation() {
    showDataWordSheet<void>(
      context,
      isScrollControlled: true,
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

  void _showFormatPanel() {
    final fontsCubit = context.read<CustomFontsCubit>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(
          12,
          0,
          12,
          MediaQuery.viewInsetsOf(context).bottom + 12,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.86,
          ),
          child: SoftSheet(
            title: 'قالب‌بندی پیشرفته',
            child: SingleChildScrollView(
              child: BlocProvider.value(
                value: fontsCubit,
                child: FormatPanel(controller: _controller),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showExportSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: SoftSheet(
          title: 'خروجی و اشتراک‌گذاری',
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ExportOption(
                  icon: HugeIcons.strokeRoundedDoc01,
                  title: 'ذخیره Word ‏(docx.)',
                  subtitle: 'فایل قابل ویرایش در ورد',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _export(pdf: false, share: false);
                  },
                ),
                _ExportOption(
                  icon: HugeIcons.strokeRoundedShare01,
                  title: 'اشتراک‌گذاری Word',
                  subtitle: 'ارسال فایل docx.',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _export(pdf: false, share: true);
                  },
                ),
                _ExportOption(
                  icon: HugeIcons.strokeRoundedPdf01,
                  title: 'ذخیره PDF',
                  subtitle: 'با همان صفحه و حاشیه سند',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _export(pdf: true, share: false);
                  },
                ),
                _ExportOption(
                  icon: HugeIcons.strokeRoundedShare01,
                  title: 'اشتراک‌گذاری PDF',
                  subtitle: 'ارسال فایل PDF',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _export(pdf: true, share: true);
                  },
                ),
                _ExportOption(
                  icon: HugeIcons.strokeRoundedPrinter,
                  title: 'پیش‌نمایش و چاپ',
                  subtitle: 'دیدن صفحه قبل از چاپ',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _printPreview();
                  },
                ),
                const SizedBox(height: 10),
                _ExportOption(
                  icon: HugeIcons.strokeRoundedPencilEdit01,
                  title: 'تغییر نام سند',
                  subtitle: 'عنوان سند در کتابخانه',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _rename();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: BlocBuilder<EditorCubit, EditorState>(
          builder: (context, state) {
            final saveLabel = switch (state.saveStatus) {
              SaveStatus.saved => 'ذخیره شد',
              SaveStatus.saving => 'در حال ذخیره…',
              SaveStatus.unsaved => 'تغییر ذخیره‌نشده',
              SaveStatus.error => 'خطای ذخیره',
            };
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Hero(
                  tag: 'doc-hero-${state.document.id}',
                  child: Material(
                    type: MaterialType.transparency,
                    child: Text(
                      state.document.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Lalezar',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Text(
                  '$saveLabel • ${Fa.digits(state.wordCount)} واژه',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: state.saveStatus == SaveStatus.error
                        ? AppColors.danger
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            );
          },
        ),
        actions: [
          _AppBarCircle(
            icon: HugeIcons.strokeRoundedLayout01,
            tooltip: 'تنظیم صفحه',
            onTap: _showPageSetup,
          ),
          const SizedBox(width: 8),
          _AppBarCircle(
            icon: HugeIcons.strokeRoundedShare01,
            tooltip: 'خروجی و اشتراک‌گذاری',
            onTap: _showExportSheet,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: BlocBuilder<EditorCubit, EditorState>(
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
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
              const SizedBox(height: 6),
              _FloatingMiniBar(
                controller: _controller,
                dictation: _dictation,
                onDictation: _showDictation,
                onFormatPanel: _showFormatPanel,
              ),
            ],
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

class _AppBarCircle extends StatelessWidget {
  const _AppBarCircle({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final List<List<dynamic>> icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: p.control,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(
              child: HugeIcon(icon: icon, size: 21, color: p.text),
            ),
          ),
        ),
      ),
    );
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
            child: Stack(
              children: [
                Container(
                  width: pageWidth,
                  constraints: BoxConstraints(minHeight: pageHeight),
                  decoration: BoxDecoration(
                    color: AppColors.page,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 22,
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
                            fontFamily: 'Lalezar',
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
                          placeholder:
                              'اینجا بنویسید یا با میکروفون دیکته کنید…',
                          padding: EdgeInsets.zero,
                          customStyles: DefaultStyles(
                            paragraph: DefaultTextBlockStyle(
                              const TextStyle(
                                fontFamily: 'Lalezar',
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
                                fontFamily: 'Lalezar',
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
                                fontFamily: 'Lalezar',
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
                                fontFamily: 'Lalezar',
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
                                fontFamily: 'Lalezar',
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
                                fontFamily: 'Lalezar',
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
                            if (page.footerText.trim().isNotEmpty)
                              page.footerText,
                            if (page.showPageNumber) 'صفحه ۱',
                          ].join('  |  '),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Lalezar',
                            fontSize: 10,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // «کادربندی» live frame over the white page, inset inside
                // the margin exactly like the DOCX/PDF output.
                if (page.hasBorder)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: _PageBorderFrame(page: page, margin: margin),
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

/// Draws the page frame (single / double / thick) in the editor and in
/// the page-setup mini preview.
class _PageBorderFrame extends StatelessWidget {
  const _PageBorderFrame({required this.page, required this.margin});

  final PageSetup page;

  /// Page margin in logical pixels at the current scale.
  final double margin;

  @override
  Widget build(BuildContext context) {
    final color = Color(
      int.parse('FF${page.borderColorHex.replaceAll('#', '')}', radix: 16),
    );
    final width =
        page.borderWidthPt *
        (page.borderStyle == PageBorderStyle.thick ? 2.5 : 1);
    Widget frame(double inset, Widget? child) => Padding(
      padding: EdgeInsets.all(inset),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: color, width: width),
        ),
        child: child,
      ),
    );
    final inset = margin * 0.55;
    return page.borderStyle == PageBorderStyle.double
        ? frame(inset, frame(3.5, null))
        : frame(inset, null);
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.onZoomOut, required this.onZoomIn});

  final VoidCallback onZoomOut;
  final VoidCallback onZoomIn;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return BlocBuilder<EditorCubit, EditorState>(
      builder: (context, state) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: p.card.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              HugeIcon(
                icon: state.saveStatus == SaveStatus.saved
                    ? HugeIcons.strokeRoundedCheckmarkCircle01
                    : HugeIcons.strokeRoundedFloppyDisk,
                size: 16,
                color: state.saveStatus == SaveStatus.error
                    ? AppColors.danger
                    : p.accent,
              ),
              const SizedBox(width: 6),
              Text(
                '${Fa.digits(state.pageCount)} صفحه • ${state.document.page.size.label}',
                style: TextStyle(
                  fontFamily: 'Lalezar',
                  fontSize: 12,
                  color: p.muted,
                ),
              ),
              const Spacer(),
              _ZoomButton(
                icon: HugeIcons.strokeRoundedZoomOutArea,
                tooltip: 'کوچک‌نمایی',
                onTap: onZoomOut,
              ),
              SizedBox(
                width: 48,
                child: Text(
                  '${Fa.digits((state.zoom * 100).round())}٪',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Lalezar',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
              ),
              _ZoomButton(
                icon: HugeIcons.strokeRoundedZoomInArea,
                tooltip: 'بزرگ‌نمایی',
                onTap: onZoomIn,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ZoomButton extends StatelessWidget {
  const _ZoomButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final List<List<dynamic>> icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: p.control,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Center(
              child: HugeIcon(icon: icon, size: 17, color: p.text),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small floating pill bar in the soft reference style: opaque white/gray
/// capsule, circular light-gray buttons with tiny labels, and the emerald
/// microphone as the only accent. Full formatting lives in the sheet.
class _FloatingMiniBar extends StatelessWidget {
  const _FloatingMiniBar({
    required this.controller,
    required this.dictation,
    required this.onDictation,
    required this.onFormatPanel,
  });

  final QuillController controller;
  final DictationCubit dictation;
  final VoidCallback onDictation;
  final VoidCallback onFormatPanel;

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
    return Center(
      child: Container(
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: p.border),
          boxShadow: [
            BoxShadow(
              color: p.shadow,
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final style = controller.getSelectionStyle().attributes;
            return Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleControl(
                  icon: HugeIcons.strokeRoundedUndo,
                  label: 'واگرد',
                  diameter: 46,
                  enabled: controller.hasUndo,
                  onTap: controller.undo,
                ),
                const SizedBox(width: 14),
                CircleControl(
                  icon: HugeIcons.strokeRoundedRightToLeftListBullet,
                  label: 'فهرست',
                  diameter: 46,
                  active: style[Attribute.list.key]?.value == 'bullet',
                  onTap: () => _toggle(Attribute.ul, Attribute.list.key),
                ),
                const SizedBox(width: 14),
                CircleControl(
                  icon: HugeIcons.strokeRoundedTextBold,
                  label: 'پررنگ',
                  diameter: 46,
                  active: _active(Attribute.bold.key),
                  onTap: () => _toggle(Attribute.bold, Attribute.bold.key),
                ),
                const SizedBox(width: 14),
                CircleControl(
                  icon: HugeIcons.strokeRoundedSlidersHorizontal,
                  label: 'قالب‌بندی',
                  diameter: 46,
                  onTap: onFormatPanel,
                ),
                const SizedBox(width: 16),
                BlocBuilder<DictationCubit, DictationState>(
                  bloc: dictation,
                  builder: (context, state) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Tooltip(
                        message: 'تایپ صوتی فارسی',
                        child: Hero(
                          tag: 'mic-hero',
                          child: Material(
                            color: state.listening
                                ? AppColors.danger
                                : AppColors.emerald,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: onDictation,
                              child: SizedBox(
                                width: 54,
                                height: 54,
                                child: Center(
                                  child: HugeIcon(
                                    icon: state.listening
                                        ? HugeIcons.strokeRoundedStop
                                        : HugeIcons.strokeRoundedMic01,
                                    color: AppColors.onEmerald,
                                    size: 25,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'دیکته',
                        style: TextStyle(
                          fontFamily: 'Lalezar',
                          fontSize: 11,
                          color: p.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ExportOption extends StatelessWidget {
  const _ExportOption({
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
    final p = SoftPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: p.border.withValues(alpha: 0.7)),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: p.control,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: HugeIcon(icon: icon, size: 22, color: p.text),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'Lalezar',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: p.text,
                        ),
                      ),
                      Text(
                        subtitle,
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
                  icon: HugeIcons.strokeRoundedArrowLeft01,
                  size: 18,
                  color: p.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PageSetupSheet extends StatelessWidget {
  const _PageSetupSheet();

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        0,
        12,
        MediaQuery.viewInsetsOf(context).bottom + 12,
      ),
      child: SoftSheet(
        title: 'تنظیم صفحه',
        child: BlocBuilder<EditorCubit, EditorState>(
          builder: (context, state) {
            final page = state.document.page;
            final cubit = context.read<EditorCubit>();
            final (wCm, hCm) = page.pageCm;
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Live mini page preview with real size/margin.
                  SoftCard(
                    child: Row(
                      children: [
                        Container(
                          width: page.landscape ? 92 : 66,
                          height: page.landscape ? 66 : 92,
                          padding: EdgeInsets.all(
                            (page.marginCm * 7).clamp(4, 26),
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.page,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: page.hasBorder
                                  ? Color(
                                      int.parse(
                                        'FF${page.borderColorHex.replaceAll('#', '')}',
                                        radix: 16,
                                      ),
                                    )
                                  : p.border,
                              width: page.hasBorder
                                  ? page.borderWidthPt *
                                        (page.borderStyle ==
                                                PageBorderStyle.thick
                                            ? 2.5
                                            : 1)
                                  : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: p.shadow,
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < 5; i++)
                                Container(
                                  height: 3,
                                  margin: const EdgeInsets.only(bottom: 5),
                                  decoration: BoxDecoration(
                                    color: i == 0
                                        ? AppColors.emerald
                                        : Colors.black12,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${page.size.label} • ${page.landscape ? 'افقی' : 'عمودی'}',
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: p.text,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${Fa.digits(wCm.toStringAsFixed(1))} × ${Fa.digits(hCm.toStringAsFixed(1))} سانتی‌متر',
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 12,
                                  color: p.muted,
                                ),
                              ),
                              Text(
                                'حاشیه ${Fa.digits(page.marginCm.toStringAsFixed(1))} سانتی‌متر',
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 12,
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
                  const SoftLabel('اندازه صفحه'),
                  CapsuleSegmented<PageSizeKind>(
                    options: const [
                      (PageSizeKind.a4, 'A4'),
                      (PageSizeKind.a5, 'A5'),
                      (PageSizeKind.letter, 'Letter'),
                    ],
                    selected: page.size,
                    onChanged: (v) =>
                        cubit.setPageSetup(page.copyWith(size: v)),
                  ),
                  const SizedBox(height: 16),
                  const SoftLabel('جهت صفحه'),
                  CapsuleSegmented<bool>(
                    options: const [(false, 'عمودی'), (true, 'افقی')],
                    selected: page.landscape,
                    onChanged: (v) =>
                        cubit.setPageSetup(page.copyWith(landscape: v)),
                  ),
                  const SizedBox(height: 18),
                  const SoftLabel('حاشیه صفحه'),
                  SoftCard(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 10,
                              activeTrackColor: p.controlActive,
                              inactiveTrackColor: p.control,
                              thumbColor: p.card,
                              overlayColor: Colors.transparent,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 13,
                                elevation: 2,
                              ),
                            ),
                            child: Slider(
                              value: page.marginCm,
                              min: 0.5,
                              max: 4,
                              divisions: 14,
                              onChanged: (v) => cubit.setPageSetup(
                                page.copyWith(marginCm: v),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${Fa.digits(page.marginCm.toStringAsFixed(1))} سم',
                          style: TextStyle(
                            fontFamily: 'Lalezar',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const SoftLabel('کادربندی صفحه'),
                  CapsuleSegmented<PageBorderStyle>(
                    options: const [
                      (PageBorderStyle.none, 'بدون کادر'),
                      (PageBorderStyle.single, 'ساده'),
                      (PageBorderStyle.double, 'دوخط'),
                      (PageBorderStyle.thick, 'ضخیم'),
                    ],
                    selected: page.borderStyle,
                    onChanged: (v) =>
                        cubit.setPageSetup(page.copyWith(borderStyle: v)),
                  ),
                  if (page.hasBorder) ...[
                    const SizedBox(height: 12),
                    SoftCard(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Text(
                                'رنگ کادر',
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: p.text,
                                ),
                              ),
                              const Spacer(),
                              for (final hex in const [
                                '064E3B',
                                'C9A227',
                                '1A1A1A',
                                '666666',
                                'B3261E',
                                '1D4ED8',
                              ]) ...[
                                Semantics(
                                  button: true,
                                  selected: page.borderColorHex == hex,
                                  label: 'رنگ کادر $hex',
                                  child: GestureDetector(
                                    onTap: () => cubit.setPageSetup(
                                      page.copyWith(borderColorHex: hex),
                                    ),
                                    child: Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Color(
                                          int.parse('FF$hex', radix: 16),
                                        ),
                                        border: Border.all(
                                          color: page.borderColorHex == hex
                                              ? AppColors.gold(p.isDark)
                                              : p.border,
                                          width: page.borderColorHex == hex
                                              ? 2.4
                                              : 1,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 10,
                                    activeTrackColor: p.controlActive,
                                    inactiveTrackColor: p.control,
                                    thumbColor: p.card,
                                    overlayColor: Colors.transparent,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 13,
                                      elevation: 2,
                                    ),
                                  ),
                                  child: Slider(
                                    value: page.borderWidthPt,
                                    min: 0.5,
                                    max: 3,
                                    divisions: 10,
                                    onChanged: (v) => cubit.setPageSetup(
                                      page.copyWith(borderWidthPt: v),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'ضخامت ${Fa.digits(page.borderWidthPt.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), ''))} پوینت',
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.text,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const SoftLabel('سربرگ و پاصفحه'),
                  SoftCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Column(
                      children: [
                        _SoftTextField(
                          label: 'سربرگ',
                          initialValue: page.headerText,
                          onChanged: (v) =>
                              cubit.setPageSetup(page.copyWith(headerText: v)),
                        ),
                        Divider(height: 1, color: p.border),
                        _SoftTextField(
                          label: 'پاصفحه',
                          initialValue: page.footerText,
                          onChanged: (v) =>
                              cubit.setPageSetup(page.copyWith(footerText: v)),
                        ),
                        Divider(height: 1, color: p.border),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'شماره صفحه خودکار',
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: p.text,
                                ),
                              ),
                            ),
                            Switch(
                              value: page.showPageNumber,
                              activeThumbColor: AppColors.onEmerald,
                              activeTrackColor: AppColors.emerald,
                              onChanged: (v) => cubit.setPageSetup(
                                page.copyWith(showPageNumber: v),
                              ),
                            ),
                          ],
                        ),
                      ],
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

class _SoftTextField extends StatelessWidget {
  const _SoftTextField({
    required this.label,
    required this.initialValue,
    required this.onChanged,
  });

  final String label;
  final String initialValue;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return TextFormField(
      initialValue: initialValue,
      onChanged: onChanged,
      style: TextStyle(fontFamily: 'Lalezar', fontSize: 14, color: p.text),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontFamily: 'Lalezar', color: p.muted),
        border: InputBorder.none,
        filled: false,
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
      ),
    );
  }
}

class _DictationSheet extends StatelessWidget {
  const _DictationSheet({required this.onImportAudio});

  final Future<void> Function() onImportAudio;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: SoftSheet(
        title: 'تایپ صوتی فارسی',
        child: BlocBuilder<DictationCubit, DictationState>(
          builder: (context, state) {
            final cubit = context.read<DictationCubit>();
            final ready = state.engineInfo?.ready ?? false;
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SoftCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            DataWordPulseRing(
                              recording: state.listening,
                              size: 46,
                              child: Hero(
                                tag: 'mic-hero',
                                child: Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: state.listening
                                        ? AppColors.danger
                                        : AppColors.emerald,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: HugeIcon(
                                      icon: state.listening
                                          ? HugeIcons.strokeRoundedStop
                                          : HugeIcons.strokeRoundedAiVoice,
                                      color: AppColors.onEmerald,
                                      size: 23,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                state.paused
                                    ? 'ضبط مکث کرده است؛ متن تا اینجا نگه داشته شده. برای ادامه «ادامه ضبط» را بزنید.'
                                    : state.listening
                                    ? 'در حال شنیدن… بگویید «نقطه»، «ویرگول»، «خط جدید» یا «پاراگراف جدید».'
                                    : 'صدا روی خود گوشی و بدون اینترنت به متن تبدیل می‌شود.',
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 13.5,
                                  height: 1.8,
                                  color: p.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (state.partialText.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: p.control.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: _LiveDictationText(
                              text: state.partialText,
                              paused: state.paused,
                              finalColor: p.text,
                            ),
                          ),
                        ],
                        if (state.recording) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              HugeIcon(
                                icon: HugeIcons.strokeRoundedTimer01,
                                size: 18,
                                color: state.paused
                                    ? p.muted
                                    : AppColors.danger,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                Fa.digits(state.elapsedLabel),
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: p.text,
                                ),
                              ),
                              if (state.paused) ...[
                                const SizedBox(width: 8),
                                Text(
                                  'مکث',
                                  style: TextStyle(
                                    fontFamily: 'Lalezar',
                                    fontSize: 12,
                                    color: p.muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                        if (!state.recording && state.finalText.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: p.control.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'متن نهایی (در سند درج شد)',
                                  style: TextStyle(
                                    fontFamily: 'Lalezar',
                                    fontSize: 11.5,
                                    color: p.muted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  state.finalText,
                                  style: TextStyle(
                                    fontFamily: 'Lalezar',
                                    height: 1.8,
                                    color: p.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (state.messageFa != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            state.messageFa!,
                            style: TextStyle(
                              fontFamily: 'Lalezar',
                              color: state.phase == DictationPhase.error
                                  ? AppColors.danger
                                  : p.muted,
                              height: 1.8,
                            ),
                          ),
                        ],
                        if (state.phase == DictationPhase.downloading) ...[
                          const SizedBox(height: 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: state.downloadProgress,
                              minHeight: 8,
                              backgroundColor: p.control,
                              color: AppColors.emerald,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'در حال آماده‌سازی مدل فارسی… ${Fa.digits((state.downloadProgress * 100).round())}٪',
                            style: TextStyle(
                              fontFamily: 'Lalezar',
                              fontSize: 12,
                              color: p.muted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            HugeIcon(
                              icon: state.modelDownloaded
                                  ? HugeIcons.strokeRoundedCheckmarkCircle02
                                  : HugeIcons.strokeRoundedDownload01,
                              size: 18,
                              color: state.modelDownloaded
                                  ? AppColors.emerald
                                  : p.muted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                state.modelDownloaded
                                    ? 'کتابخانه تایپ صوتی آماده کار آفلاین است'
                                          '${state.modelSizeBytes > 0 ? ' (${Fa.digits((state.modelSizeBytes / (1024 * 1024)).toStringAsFixed(0))} مگابایت)' : ''}.'
                                    : 'کتابخانه تایپ صوتی هنوز آماده نشده است.',
                                style: TextStyle(
                                  fontFamily: 'Lalezar',
                                  fontSize: 12,
                                  height: 1.7,
                                  color: p.muted,
                                ),
                              ),
                            ),
                            if (state.modelDownloaded && !state.recording)
                              TextButton.icon(
                                onPressed: () async {
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (dialogContext) => AlertDialog(
                                      title: const Text('حذف کتابخانه؟'),
                                      content: const Text(
                                        'مدل استخراج‌شده حذف و فضا آزاد می‌شود؛ '
                                        'برای دیکته دوباره از داخل برنامه آماده می‌شود، بدون اینترنت.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(
                                            dialogContext,
                                            false,
                                          ),
                                          child: const Text('انصراف'),
                                        ),
                                        FilledButton(
                                          onPressed: () => Navigator.pop(
                                            dialogContext,
                                            true,
                                          ),
                                          child: const Text('حذف'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (ok == true) cubit.deleteModel();
                                },
                                icon: HugeIcon(
                                  icon: HugeIcons.strokeRoundedDelete02,
                                  size: 16,
                                  color: AppColors.danger,
                                ),
                                label: const Text(
                                  'حذف کتابخانه',
                                  style: TextStyle(
                                    fontFamily: 'Lalezar',
                                    color: AppColors.danger,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  DataWordExpandableGlassCard(
                    title: 'فرمان‌های صوتی',
                    child: Text(
                      '«نقطه»، «ویرگول»، «علامت سؤال»، «خط جدید» و «پاراگراف جدید» را وسط صحبت بگویید تا نشانه‌گذاری خودکار انجام شود.',
                      style: TextStyle(
                        fontFamily: 'Lalezar',
                        fontSize: 13,
                        height: 1.9,
                        color: p.text,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DataWordTabSwitcher(
                    child: KeyedSubtree(
                      key: ValueKey(state.phase),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (state.recording) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      side: BorderSide(color: p.border),
                                      foregroundColor: p.text,
                                    ),
                                    onPressed: state.paused
                                        ? cubit.resumeListening
                                        : cubit.pauseListening,
                                    icon: HugeIcon(
                                      icon: state.paused
                                          ? HugeIcons.strokeRoundedPlay
                                          : HugeIcons.strokeRoundedPause,
                                      color: p.text,
                                    ),
                                    label: Text(
                                      state.paused ? 'ادامه ضبط' : 'مکث',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      side: const BorderSide(
                                        color: AppColors.danger,
                                      ),
                                      foregroundColor: AppColors.danger,
                                    ),
                                    onPressed: cubit.cancelListening,
                                    icon: const HugeIcon(
                                      icon: HugeIcons.strokeRoundedCancelCircle,
                                      color: AppColors.danger,
                                    ),
                                    label: const Text('لغو ضبط'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                side: BorderSide(color: p.border),
                                foregroundColor: p.text,
                              ),
                              onPressed: cubit.restartListening,
                              icon: HugeIcon(
                                icon: HugeIcons.strokeRoundedRefresh,
                                color: p.text,
                              ),
                              label: const Text(
                                'ری‌استارت (پاک‌کردن همین بخش و شروع از نو)',
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.danger,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                              ),
                              onPressed: () {
                                DataWordHaptics.recordToggle();
                                cubit.stopListening();
                              },
                              icon: const HugeIcon(
                                icon: HugeIcons.strokeRoundedStop,
                                color: AppColors.onEmerald,
                              ),
                              label: const Text('استاپ و درج متن نهایی'),
                            ),
                          ] else if (ready)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                              ),
                              onPressed: () {
                                DataWordHaptics.recordToggle();
                                cubit.startListening();
                              },
                              icon: const HugeIcon(
                                icon: HugeIcons.strokeRoundedMic01,
                                color: AppColors.onEmerald,
                              ),
                              label: const Text('شروع دیکته'),
                            )
                          else if (state.engineInfo?.status ==
                              EngineStatus.modelMissing)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                              ),
                              onPressed:
                                  state.phase == DictationPhase.downloading
                                  ? null
                                  : cubit.downloadModel,
                              icon: const HugeIcon(
                                icon: HugeIcons.strokeRoundedDownload01,
                                color: AppColors.onEmerald,
                              ),
                              label: const Text(
                                'آماده‌سازی کتابخانه تایپ صوتی',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: p.border),
                      foregroundColor: p.text,
                    ),
                    onPressed: ready ? onImportAudio : null,
                    icon: HugeIcon(
                      icon: HugeIcons.strokeRoundedFileImport,
                      color: p.text,
                    ),
                    label: const Text('تبدیل فایل صوتی به متن'),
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

/// Live dictation text: newest words strong blue, older words fade
/// word-by-word to the final color («طیف آبی»). While paused the whole
/// text takes a soft skeleton shimmer. Reduce Motion: plain final
/// color, no shimmer. Only this small widget rebuilds per partial —
/// the document itself is untouched until stop.
class _LiveDictationText extends StatefulWidget {
  const _LiveDictationText({
    required this.text,
    required this.paused,
    required this.finalColor,
  });

  final String text;
  final bool paused;
  final Color finalColor;

  @override
  State<_LiveDictationText> createState() => _LiveDictationTextState();
}

class _LiveDictationTextState extends State<_LiveDictationText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didUpdateWidget(_LiveDictationText old) {
    super.didUpdateWidget(old);
    _syncShimmer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncShimmer();
  }

  void _syncShimmer() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (widget.paused && !reduceMotion) {
      if (!_shimmer.isAnimating) _shimmer.repeat();
    } else {
      _shimmer.stop();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final words = LiveTextAging.ageWords(widget.text);
    final rich = RichText(
      textAlign: TextAlign.justify,
      textDirection: TextDirection.rtl,
      text: TextSpan(
        style: const TextStyle(fontFamily: 'Lalezar', height: 1.8),
        children: [
          for (final (index, w) in words.indexed)
            TextSpan(
              text: index == words.length - 1 ? w.word : '${w.word} ',
              style: TextStyle(
                color: reduceMotion
                    ? widget.finalColor
                    : LiveTextAging.colorFor(w.age, widget.finalColor),
                fontWeight: !reduceMotion && w.age == 0
                    ? FontWeight.w700
                    : FontWeight.w400,
              ),
            ),
        ],
      ),
    );
    if (!widget.paused || reduceMotion) return rich;
    // Paused: skeleton shimmer over the whole live text.
    return AnimatedBuilder(
      animation: _shimmer,
      builder: (context, child) {
        final t = _shimmer.value;
        return ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(-1 + 2 * t, 0),
            end: Alignment(1 + 2 * t, 0),
            colors: [
              widget.finalColor.withValues(alpha: 0.35),
              widget.finalColor.withValues(alpha: 0.75),
              widget.finalColor.withValues(alpha: 0.35),
            ],
            stops: const [0.35, 0.5, 0.65],
          ).createShader(bounds),
          blendMode: BlendMode.srcIn,
          child: child,
        );
      },
      child: rich,
    );
  }
}
