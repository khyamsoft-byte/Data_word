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

class HomePage extends StatelessWidget {
  const HomePage({super.key});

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
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.emerald,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const HugeIcon(
                        icon: HugeIcons.strokeRoundedDoc01,
                        color: AppColors.onEmerald,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'دیتا ورد',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'تایپ صوتی فارسی و ویرایش سند Word',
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
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: _ActionCard(
                        icon: HugeIcons.strokeRoundedFileAdd,
                        title: 'سند جدید',
                        subtitle: 'صفحه خالی A4',
                        primary: true,
                        onTap: () => _newDocument(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ActionCard(
                        icon: HugeIcons.strokeRoundedFolderOpen,
                        title: 'بازکردن Word',
                        subtitle: 'فایل docx.',
                        onTap: () => _openWordFile(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ActionCard(
                        icon: HugeIcons.strokeRoundedMic01,
                        title: 'تایپ صوتی',
                        subtitle: 'فارسی و آفلاین',
                        onTap: () => _voiceDocument(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text(
                  'سندهای اخیر',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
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
                  return const SliverToBoxAdapter(
                    child: _EmptyState(
                      icon: HugeIcons.strokeRoundedNote01,
                      message: 'هنوز سندی ندارید.\nبا «سند جدید» یا «تایپ صوتی» شروع کنید.',
                    ),
                  );
                }
                return SliverList.builder(
                  itemCount: state.documents.length,
                  itemBuilder: (context, i) {
                    final doc = state.documents[i];
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: Card(
                        child: ListTile(
                          leading: const HugeIcon(
                            icon: HugeIcons.strokeRoundedDoc02,
                            color: AppColors.emerald,
                          ),
                          title: Text(
                            doc.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${Fa.digits(doc.wordCount)} کلمه • '
                            '${Fa.digits(doc.estimatedPages)} صفحه • '
                            '${Fa.relativeTime(doc.updatedAt)}'
                            '${doc.sourceFileName != null ? ' • از ${doc.sourceFileName}' : ''}',
                          ),
                          trailing: PopupMenuButton<String>(
                            icon: HugeIcon(
                              icon: HugeIcons.strokeRoundedMoreVertical,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            onSelected: (value) async {
                              if (value == 'delete') {
                                await context.read<LibraryCubit>().delete(
                                  doc.id,
                                );
                              } else if (value == 'rename') {
                                if (context.mounted) {
                                  await _rename(context, doc);
                                }
                              }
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
                          onTap: () => _openEditor(context, doc),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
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

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.primary = false,
  });

  final List<List<dynamic>> icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = primary ? AppColors.onEmerald : theme.colorScheme.onSurface;
    return Material(
      color: primary ? AppColors.emerald : theme.cardTheme.color,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color:
                  (theme.brightness == Brightness.dark
                          ? AppColors.goldDark
                          : AppColors.goldLight)
                      .withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            children: [
              HugeIcon(icon: icon, color: fg, size: 30),
              const SizedBox(height: 10),
              Text(
                title,
                style: TextStyle(fontWeight: FontWeight.w700, color: fg),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: fg.withValues(alpha: 0.75),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
    return Padding(
      padding: const EdgeInsets.all(36),
      child: Column(
        children: [
          HugeIcon(
            icon: icon,
            size: 52,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.8,
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 14),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
