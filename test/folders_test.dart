import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/document_model.dart';
import 'package:word_voice/features/library/document_store.dart';
import 'package:word_voice/features/library/library_cubit.dart';

void main() {
  group('folder model', () {
    test('old document JSON without folderId loads as no folder', () {
      final doc = WordDocumentModel.fromJson({
        'id': 'old-1',
        'title': 'سند قدیمی',
        'createdAt': '2026-01-01T00:00:00.000',
        'updatedAt': '2026-01-01T00:00:00.000',
        'blocks': [
          {
            'k': 'paragraph',
            'a': 'right',
            'lh': 1.5,
            'r': [
              {'t': 'متن'},
            ],
          },
        ],
      });
      expect(doc.folderId, isNull);
      expect(doc.title, 'سند قدیمی');
    });

    test('folderId round-trips through JSON', () {
      final doc = WordDocumentModel.blank(folderId: 'folder-9');
      final back = WordDocumentModel.decode(doc.encode());
      expect(back.folderId, 'folder-9');
    });

    test('DocumentFolder JSON round-trip and tone by seed', () {
      final folder = DocumentFolder.create('قراردادها', seed: 0);
      final back = DocumentFolder.fromJson(folder.toJson());
      expect(back.name, 'قراردادها');
      expect(back.seed, 0);
      expect(back.verdant, isTrue);
      expect(DocumentFolder.create('نامه‌ها', seed: 1).verdant, isFalse);
    });
  });

  group('library folders', () {
    late LibraryCubit cubit;

    setUp(() async {
      cubit = LibraryCubit(await DocumentStore.open());
      await cubit.load();
    });

    tearDown(() => cubit.close());

    test('create, move, rename and delete folder keeps documents', () async {
      final folder = await cubit.createFolder('قراردادها');
      expect(cubit.state.folders, hasLength(1));

      final doc = await cubit.createBlank();
      expect(doc.folderId, isNull);
      await cubit.moveDocument(doc.id, folder.id);
      expect(cubit.state.docsInFolder(folder.id), hasLength(1));
      expect(cubit.state.folderName(folder.id), 'قراردادها');

      await cubit.renameFolder(folder, 'قراردادهای ۱۴۰۵');
      expect(cubit.state.folders.single.name, 'قراردادهای ۱۴۰۵');

      await cubit.deleteFolder(folder.id);
      expect(cubit.state.folders, isEmpty);
      // Document survives, now without a folder.
      expect(cubit.state.documents, hasLength(1));
      expect(cubit.state.documents.single.folderId, isNull);
    });

    test('createBlankInFolder puts the document in the folder', () async {
      final folder = await cubit.createFolder('نامه‌ها');
      final doc = await cubit.createBlankInFolder(folder.id);
      expect(doc.folderId, folder.id);
      expect(cubit.state.docsInFolder(folder.id).single.id, doc.id);
    });

    test('createBlank with subject and chosen folder', () async {
      final folder = await cubit.createFolder('قراردادها');
      final doc = await cubit.createBlank(
        title: '  قرارداد همکاری ۱۴۰۵  ',
        folderId: folder.id,
      );
      expect(doc.title, 'قرارداد همکاری ۱۴۰۵');
      expect(doc.folderId, folder.id);
      expect(cubit.state.docsInFolder(folder.id).single.id, doc.id);
    });

    test('createBlank without folder and empty subject defaults', () async {
      final doc = await cubit.createBlank(title: '   ');
      expect(doc.title, 'سند بدون عنوان');
      expect(doc.folderId, isNull);
      expect(cubit.state.documents.single.id, doc.id);
    });

    test('createBlankInFolder keeps folder and takes subject', () async {
      final folder = await cubit.createFolder('نامه‌ها');
      final doc = await cubit.createBlankInFolder(
        folder.id,
        title: 'نامه به مدیریت',
      );
      expect(doc.title, 'نامه به مدیریت');
      expect(doc.folderId, folder.id);
    });

    test('moveDocument back to no folder', () async {
      final folder = await cubit.createFolder('پروژه‌ها');
      final doc = await cubit.createBlankInFolder(folder.id);
      await cubit.moveDocument(doc.id, null);
      expect(cubit.state.docsInFolder(folder.id), isEmpty);
      expect(cubit.state.documents.single.folderId, isNull);
    });
  });
}
