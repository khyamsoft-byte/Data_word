import 'package:flutter_test/flutter_test.dart';
import 'package:word_voice/core/document_model.dart';
import 'package:word_voice/core/persian.dart';
import 'package:word_voice/features/home/recent_docs.dart';

WordDocumentModel _doc(String title, String body, DateTime updated) {
  return WordDocumentModel(
    id: title,
    title: title,
    blocks: [
      DocBlock(runs: [TextRun(body)]),
    ],
    createdAt: updated,
    updatedAt: updated,
  );
}

void main() {
  final now = DateTime(2027, 1, 1, 12);
  final today = _doc('نامه اداری', 'درخواست مرخصی سالانه', now);
  final yesterday = _doc(
    'صورت‌جلسه تیم',
    'مصوبات جلسه هفتگی',
    now.subtract(const Duration(days: 1)),
  );
  final old = _doc(
    'قرارداد همکاری',
    'ماده یک موضوع قرارداد',
    now.subtract(const Duration(days: 20)),
  );
  final docs = [old, today, yesterday];

  test('search matches title and body, Arabic letters normalised', () {
    expect(docMatchesQuery(today, 'نامه'), isTrue);
    expect(docMatchesQuery(today, 'مرخصي'), isTrue); // Arabic ي
    expect(docMatchesQuery(yesterday, 'صورت جلسه'), isTrue); // ZWNJ -> space
    expect(docMatchesQuery(today, 'قرارداد'), isFalse);
    expect(docMatchesQuery(today, ''), isTrue);
  });

  test('search combines with date filter and sort', () {
    final week = visibleDocs(
      docs,
      query: '',
      filter: RecentFilter.week,
      sort: RecentSort.newest,
      now: now,
    );
    expect(week.map((d) => d.title), ['نامه اداری', 'صورت‌جلسه تیم']);

    final found = visibleDocs(
      docs,
      query: 'قرارداد',
      filter: RecentFilter.week,
      sort: RecentSort.newest,
      now: now,
    );
    expect(found, isEmpty); // old doc filtered out by the week filter

    final byName = visibleDocs(
      docs,
      query: '',
      filter: RecentFilter.all,
      sort: RecentSort.name,
      now: now,
    );
    expect(byName.first.title, 'صورت‌جلسه تیم');
  });

  test('latestDoc picks the most recently edited, null when empty', () {
    expect(latestDoc(docs)?.title, 'نامه اداری');
    expect(latestDoc(const []), isNull);
  });

  test('todayLabel is a real Jalali date with Persian digits', () {
    // 2027-01-01 is a Friday, 11 Dey 1405.
    expect(Fa.todayLabel(DateTime(2027, 1, 1)), 'جمعه ۱۱ دی ۱۴۰۵');
  });
}
