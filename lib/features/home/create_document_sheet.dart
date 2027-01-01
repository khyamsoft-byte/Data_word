import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/app_theme.dart';
import '../../core/document_model.dart';
import '../../core/motion/data_word_page_transitions.dart';
import '../editor/soft_ui.dart';
import '../library/library_cubit.dart';
import 'glass_folders.dart' show showFolderNameDialog;

/// Result of the «ساخت سند» sheet: the subject the user typed (may be
/// empty, the cubit falls back to «سند بدون عنوان») and the chosen
/// folder, or null for «بدون پوشه».
typedef CreateDocumentChoice = ({String title, String? folderId});

/// Soft sheet shown before creating a blank document (Amir, 2027-01-01):
/// asks for the document subject and lets the user pick a folder
/// («بدون پوشه», an existing folder, or a brand-new one created right
/// here). When [preselectedFolder] is given — creating from inside a
/// folder — that folder stays fixed and only the subject is asked.
Future<CreateDocumentChoice?> showCreateDocumentSheet(
  BuildContext context, {
  DocumentFolder? preselectedFolder,
}) {
  final library = context.read<LibraryCubit>();
  return showDataWordSheet<CreateDocumentChoice>(
    context,
    isScrollControlled: true,
    builder: (ctx) => BlocProvider.value(
      value: library,
      child: _CreateDocumentSheet(preselectedFolder: preselectedFolder),
    ),
  );
}

class _CreateDocumentSheet extends StatefulWidget {
  const _CreateDocumentSheet({this.preselectedFolder});

  final DocumentFolder? preselectedFolder;

  @override
  State<_CreateDocumentSheet> createState() => _CreateDocumentSheetState();
}

class _CreateDocumentSheetState extends State<_CreateDocumentSheet> {
  final _titleController = TextEditingController();
  String? _folderId;
  bool _creatingFolder = false;

  bool get _folderLocked => widget.preselectedFolder != null;

  @override
  void initState() {
    super.initState();
    _folderId = widget.preselectedFolder?.id;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _createFolderHere() async {
    if (_creatingFolder) return;
    final name = await showFolderNameDialog(context, title: 'پوشه جدید');
    if (name == null || !mounted) return;
    setState(() => _creatingFolder = true);
    final folder = await context.read<LibraryCubit>().createFolder(name);
    if (!mounted) return;
    setState(() {
      _creatingFolder = false;
      _folderId = folder.id;
    });
  }

  void _confirm() {
    Navigator.pop<CreateDocumentChoice>(context, (
      title: _titleController.text,
      folderId: _folderId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    final gold = AppColors.gold(p.isDark);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, 10 + bottomInset),
      child: SoftSheet(
        title: 'ساخت سند',
        subtitle: 'موضوع سند و پوشه‌اش را انتخاب کنید',
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'موضوع سند',
                style: TextStyle(
                  fontFamily: 'Lalezar',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _titleController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _confirm(),
                decoration: InputDecoration(
                  hintText: 'مثلاً قرارداد همکاری ۱۴۰۵',
                  helperText: 'خالی بماند، «سند بدون عنوان» می‌شود',
                  helperStyle: TextStyle(
                    fontFamily: 'Lalezar',
                    fontSize: 11.5,
                    color: p.muted,
                  ),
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
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: gold, width: 1.4),
                  ),
                ),
                style: const TextStyle(fontFamily: 'Lalezar', fontSize: 15),
              ),
              const SizedBox(height: 16),
              Text(
                'پوشه',
                style: TextStyle(
                  fontFamily: 'Lalezar',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 8),
              if (_folderLocked)
                _FolderChoiceRow(
                  label: widget.preselectedFolder!.name,
                  selected: true,
                  enabled: false,
                  onTap: null,
                )
              else ...[
                _FolderChoiceRow(
                  label: 'بدون پوشه',
                  selected: _folderId == null,
                  onTap: () => setState(() => _folderId = null),
                ),
                BlocBuilder<LibraryCubit, LibraryState>(
                  builder: (context, state) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final folder in state.folders) ...[
                          const SizedBox(height: 8),
                          _FolderChoiceRow(
                            label: folder.name,
                            selected: _folderId == folder.id,
                            onTap: () =>
                                setState(() => _folderId = folder.id),
                          ),
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 8),
                _FolderChoiceRow(
                  label: 'ساخت پوشه جدید',
                  selected: false,
                  isCreate: true,
                  onTap: _creatingFolder ? null : _createFolderHere,
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                        side: BorderSide(color: p.border),
                        foregroundColor: p.muted,
                      ),
                      child: const Text(
                        'انصراف',
                        style: TextStyle(
                          fontFamily: 'Lalezar',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _confirm,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: AppColors.emerald,
                        foregroundColor: AppColors.onEmerald,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                          side: BorderSide(
                            color: gold.withValues(alpha: 0.85),
                            width: 1.2,
                          ),
                        ),
                      ),
                      child: const Text(
                        'ساخت سند',
                        style: TextStyle(
                          fontFamily: 'Lalezar',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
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

class _FolderChoiceRow extends StatelessWidget {
  const _FolderChoiceRow({
    required this.label,
    required this.selected,
    required this.onTap,
    this.enabled = true,
    this.isCreate = false,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool enabled;
  final bool isCreate;

  @override
  Widget build(BuildContext context) {
    final p = SoftPalette.of(context);
    final gold = AppColors.gold(p.isDark);
    return Semantics(
      button: enabled,
      selected: selected,
      label: label,
      child: Material(
        color: selected
            ? (p.isDark ? AppColors.darkSurface : const Color(0xFFE4EFE9))
            : p.card,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? gold.withValues(alpha: 0.85)
                    : p.border.withValues(alpha: 0.8),
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                if (isCreate)
                  Image.asset(
                    'assets/images/folder_new.webp',
                    width: 34,
                    height: 34,
                    fit: BoxFit.contain,
                    cacheWidth: 102,
                    cacheHeight: 102,
                    excludeFromSemantics: true,
                  )
                else
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedFolder01,
                    size: 22,
                    color: selected ? p.accent : p.muted,
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Lalezar',
                      fontSize: 14,
                      fontWeight: selected
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                ),
                if (selected)
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedTick02,
                    size: 20,
                    color: p.accent,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
