import '../../core/document_model.dart';

enum RecentFilter { all, today, week }

enum RecentSort { newest, oldest, name }

/// Normalises Persian/Arabic text for search: Arabic ي/ك/ة become Persian
/// ی/ک/ه, ZWNJ becomes a space, Persian/Arabic digits become Latin, and
/// everything is lower-cased with collapsed whitespace.
String normalizeForSearch(String input) {
  const persianDigits = '۰۱۲۳۴۵۶۷۸۹';
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  final buffer = StringBuffer();
  for (final ch in input.split('')) {
    final p = persianDigits.indexOf(ch);
    final a = arabicDigits.indexOf(ch);
    if (p >= 0) {
      buffer.write(p);
    } else if (a >= 0) {
      buffer.write(a);
    } else {
      buffer.write(switch (ch) {
        'ي' => 'ی',
        'ك' => 'ک',
        'ة' => 'ه',
        '‌' => ' ',
        _ => ch,
      });
    }
  }
  return buffer.toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// True when [doc]'s title or body text contains the (normalised) query.
/// An empty query matches everything.
bool docMatchesQuery(WordDocumentModel doc, String query) {
  final q = normalizeForSearch(query);
  if (q.isEmpty) return true;
  return normalizeForSearch(doc.title).contains(q) ||
      normalizeForSearch(doc.plainText).contains(q);
}

bool docMatchesFilter(
  WordDocumentModel doc,
  RecentFilter filter,
  DateTime now,
) {
  return switch (filter) {
    RecentFilter.all => true,
    RecentFilter.today =>
      doc.updatedAt.year == now.year &&
          doc.updatedAt.month == now.month &&
          doc.updatedAt.day == now.day,
    RecentFilter.week => doc.updatedAt.isAfter(
      now.subtract(const Duration(days: 7)),
    ),
  };
}

/// Applies search + date filter + sort to the recents list.
List<WordDocumentModel> visibleDocs(
  List<WordDocumentModel> docs, {
  required String query,
  required RecentFilter filter,
  required RecentSort sort,
  required DateTime now,
}) {
  final visible = docs
      .where(
        (d) => docMatchesFilter(d, filter, now) && docMatchesQuery(d, query),
      )
      .toList();
  switch (sort) {
    case RecentSort.newest:
      visible.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    case RecentSort.oldest:
      visible.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    case RecentSort.name:
      visible.sort((a, b) => a.title.compareTo(b.title));
  }
  return visible;
}

/// The most recently edited document, or null when there are none.
WordDocumentModel? latestDoc(List<WordDocumentModel> docs) {
  if (docs.isEmpty) return null;
  return docs.reduce((a, b) => a.updatedAt.isAfter(b.updatedAt) ? a : b);
}
