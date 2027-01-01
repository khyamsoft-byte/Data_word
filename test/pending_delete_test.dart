import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/document_model.dart';
import 'package:word_voice/features/library/document_store.dart';
import 'package:word_voice/features/library/library_cubit.dart';

/// Hand-fired timer so the 5-second undo countdown is deterministic.
class FakeTimer implements Timer {
  FakeTimer(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;
  bool cancelled = false;
  bool fired = false;

  void fire() {
    if (cancelled || fired) return;
    fired = true;
    callback();
  }

  @override
  void cancel() => cancelled = true;

  @override
  bool get isActive => !cancelled && !fired;

  @override
  int get tick => fired ? 1 : 0;
}

void main() {
  group('pending delete (swipe + undo bar)', () {
    late DocumentStore store;
    late LibraryCubit cubit;
    late List<FakeTimer> timers;
    late List<WordDocumentModel> docs;

    setUp(() async {
      store = await DocumentStore.open();
      timers = [];
      cubit = LibraryCubit(
        store,
        timerFactory: (duration, callback) {
          final timer = FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        },
      );
      docs = [
        for (final title in ['اول', 'دوم', 'سوم'])
          WordDocumentModel.blank()..title = title,
      ];
      for (final doc in docs) {
        await store.save(doc);
      }
      await cubit.load();
    });

    tearDown(() => cubit.close());

    WordDocumentModel byTitle(String title) =>
        cubit.state.documents.firstWhere((d) => d.title == title);

    test('requestDelete hides the doc but storage keeps it', () async {
      final target = byTitle('دوم');
      await cubit.requestDelete(target);

      expect(cubit.state.documents.map((d) => d.title), isNot(contains('دوم')));
      expect(cubit.state.pendingDelete?.document.id, target.id);
      expect(timers.single.duration, const Duration(seconds: 5));
      // Not deleted from storage yet.
      expect((await store.list()).map((d) => d.id), contains(target.id));
    });

    test('undo restores the doc at its old position', () async {
      final before = cubit.state.documents.map((d) => d.id).toList();
      await cubit.requestDelete(byTitle('دوم'));
      cubit.undoDelete();

      expect(cubit.state.pendingDelete, isNull);
      expect(cubit.state.documents.map((d) => d.id).toList(), before);
      expect(timers.single.cancelled, isTrue);
      expect((await store.list()), hasLength(3));
    });

    test('countdown finish deletes from storage', () async {
      final target = byTitle('اول');
      await cubit.requestDelete(target);
      timers.single.fire();
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.pendingDelete, isNull);
      expect((await store.list()).map((d) => d.id), isNot(contains(target.id)));
      expect(cubit.state.documents, hasLength(2));
    });

    test(
      'second delete finalises the first, bar moves to the new one',
      () async {
        final first = byTitle('اول');
        final second = byTitle('سوم');
        await cubit.requestDelete(first);
        await cubit.requestDelete(second);

        // First is really gone; second is only pending.
        final stored = (await store.list()).map((d) => d.id);
        expect(stored, isNot(contains(first.id)));
        expect(stored, contains(second.id));
        expect(cubit.state.pendingDelete?.document.id, second.id);
        expect(cubit.state.documents.map((d) => d.title), ['دوم']);

        // Undo now only brings back the second.
        cubit.undoDelete();
        expect(cubit.state.documents.map((d) => d.title), contains('سوم'));
        expect((await store.list()), hasLength(2));
      },
    );

    test('load during countdown does not resurrect the hidden doc', () async {
      await cubit.requestDelete(byTitle('دوم'));
      await cubit.load();
      expect(cubit.state.documents.map((d) => d.title), isNot(contains('دوم')));
      expect(cubit.state.pendingDelete, isNotNull);
    });

    test('closing during countdown keeps the document in storage', () async {
      final target = byTitle('دوم');
      await cubit.requestDelete(target);
      await cubit.close();
      // Timer died with the cubit; storage was never touched.
      expect(timers.single.cancelled, isTrue);
      expect((await store.list()).map((d) => d.id), contains(target.id));
      // tearDown closes again; make it harmless.
      cubit = LibraryCubit(store);
    });
  });
}
