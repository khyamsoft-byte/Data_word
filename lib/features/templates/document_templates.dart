import '../../core/document_model.dart';

/// A ready-made starting document. Templates contain only structure and
/// professional placeholder text («……») — never fake personal data.
class DocumentTemplate {
  const DocumentTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.documentTitle,
    required this.blocks,
  });

  final String id;
  final String title;
  final String subtitle;
  final String documentTitle;
  final List<DocBlock> blocks;

  WordDocumentModel createDocument({DateTime? now}) {
    final created = now ?? DateTime.now();
    return WordDocumentModel(
      id: created.microsecondsSinceEpoch.toString(),
      title: documentTitle,
      blocks: blocks,
      createdAt: created,
      updatedAt: created,
    );
  }
}

const documentTemplates = <DocumentTemplate>[
  DocumentTemplate(
    id: 'official-letter',
    title: 'نامه اداری',
    subtitle: 'رسمی و سازمانی',
    documentTitle: 'نامه اداری',
    blocks: [
      DocBlock(
        align: BlockAlign.left,
        runs: [TextRun('شماره: ……\nتاریخ: ……\nپیوست: ……')],
      ),
      DocBlock(
        kind: BlockKind.heading1,
        align: BlockAlign.center,
        runs: [TextRun('نامه اداری')],
      ),
      DocBlock(runs: [TextRun('مدیرعامل محترم ……')]),
      DocBlock(runs: [TextRun('با سلام و احترام،')]),
      DocBlock(
        align: BlockAlign.justify,
        runs: [
          TextRun(
            'به استحضار می‌رساند …… . خواهشمند است دستور فرمایید موضوع بررسی و نتیجه به این واحد اعلام گردد.',
          ),
        ],
      ),
      DocBlock(
        align: BlockAlign.justify,
        runs: [
          TextRun('پیشاپیش از همکاری و مساعدت جنابعالی سپاسگزاری می‌شود.'),
        ],
      ),
      DocBlock(runs: [TextRun('با احترام\n……\nسمت: ……')]),
    ],
  ),
  DocumentTemplate(
    id: 'meeting-minutes',
    title: 'صورت‌جلسه',
    subtitle: 'جلسات و مصوبات',
    documentTitle: 'صورت‌جلسه',
    blocks: [
      DocBlock(
        kind: BlockKind.heading1,
        align: BlockAlign.center,
        runs: [TextRun('صورت‌جلسه')],
      ),
      DocBlock(
        runs: [
          TextRun('موضوع جلسه: ……\nتاریخ: ……   ساعت: ……\nمحل برگزاری: ……'),
        ],
      ),
      DocBlock(kind: BlockKind.heading2, runs: [TextRun('حاضران')]),
      DocBlock(kind: BlockKind.bullet, runs: [TextRun('……')]),
      DocBlock(kind: BlockKind.bullet, runs: [TextRun('……')]),
      DocBlock(kind: BlockKind.heading2, runs: [TextRun('شرح جلسه')]),
      DocBlock(
        align: BlockAlign.justify,
        runs: [
          TextRun(
            'در این جلسه، موضوع …… مورد بحث و بررسی قرار گرفت و موارد زیر مطرح شد:',
          ),
        ],
      ),
      DocBlock(kind: BlockKind.heading2, runs: [TextRun('مصوبات')]),
      DocBlock(
        kind: BlockKind.numbered,
        runs: [TextRun('مقرر گردید …… تا تاریخ …… انجام شود.')],
      ),
      DocBlock(kind: BlockKind.numbered, runs: [TextRun('مسئول پیگیری: ……')]),
      DocBlock(
        align: BlockAlign.justify,
        runs: [TextRun('جلسه در ساعت …… به پایان رسید.')],
      ),
    ],
  ),
  DocumentTemplate(
    id: 'contract',
    title: 'قرارداد',
    subtitle: 'حقوقی و تعهدآور',
    documentTitle: 'قرارداد',
    blocks: [
      DocBlock(
        kind: BlockKind.heading1,
        align: BlockAlign.center,
        runs: [TextRun('قرارداد')],
      ),
      DocBlock(
        align: BlockAlign.justify,
        runs: [
          TextRun('این قرارداد در تاریخ …… میان طرف‌های زیر منعقد می‌گردد:'),
        ],
      ),
      DocBlock(kind: BlockKind.heading2, runs: [TextRun('طرف اول')]),
      DocBlock(
        align: BlockAlign.justify,
        runs: [
          TextRun('آقا/خانم/شرکت …… به شماره ملی/شناسه ملی …… به نشانی ……'),
        ],
      ),
      DocBlock(kind: BlockKind.heading2, runs: [TextRun('طرف دوم')]),
      DocBlock(
        align: BlockAlign.justify,
        runs: [
          TextRun('آقا/خانم/شرکت …… به شماره ملی/شناسه ملی …… به نشانی ……'),
        ],
      ),
      DocBlock(
        kind: BlockKind.heading2,
        runs: [TextRun('ماده ۱ ـ موضوع قرارداد')],
      ),
      DocBlock(
        align: BlockAlign.justify,
        runs: [TextRun('موضوع این قرارداد عبارت است از …… .')],
      ),
      DocBlock(
        kind: BlockKind.heading2,
        runs: [TextRun('ماده ۲ ـ مدت قرارداد')],
      ),
      DocBlock(
        align: BlockAlign.justify,
        runs: [TextRun('مدت قرارداد از تاریخ …… تا تاریخ …… تعیین می‌گردد.')],
      ),
      DocBlock(
        kind: BlockKind.heading2,
        runs: [TextRun('ماده ۳ ـ مبلغ و نحوه پرداخت')],
      ),
      DocBlock(
        align: BlockAlign.justify,
        runs: [
          TextRun('مبلغ قرارداد …… تومان است که به شرح …… پرداخت می‌شود.'),
        ],
      ),
      DocBlock(
        kind: BlockKind.heading2,
        runs: [TextRun('ماده ۴ ـ تعهدات طرف‌ها')],
      ),
      DocBlock(
        kind: BlockKind.numbered,
        runs: [TextRun('طرف اول متعهد است …… .')],
      ),
      DocBlock(
        kind: BlockKind.numbered,
        runs: [TextRun('طرف دوم متعهد است …… .')],
      ),
      DocBlock(
        align: BlockAlign.justify,
        runs: [
          TextRun('این قرارداد در …… نسخه تنظیم شد و هر نسخه حکم واحد دارد.'),
        ],
      ),
      DocBlock(runs: [TextRun('امضای طرف اول: ……        امضای طرف دوم: ……')]),
    ],
  ),
  DocumentTemplate(
    id: 'resume',
    title: 'رزومه',
    subtitle: 'شخصی و حرفه‌ای',
    documentTitle: 'رزومه',
    blocks: [
      DocBlock(
        kind: BlockKind.heading1,
        align: BlockAlign.center,
        runs: [TextRun('نام و نام خانوادگی')],
      ),
      DocBlock(align: BlockAlign.center, runs: [TextRun('عنوان شغلی: ……')]),
      DocBlock(runs: [TextRun('تلفن: ……   ایمیل: ……   شهر محل سکونت: ……')]),
      DocBlock(kind: BlockKind.heading2, runs: [TextRun('درباره من')]),
      DocBlock(
        align: BlockAlign.justify,
        runs: [TextRun('…… سال تجربه در حوزه …… دارم و در …… تخصص دارم.')],
      ),
      DocBlock(kind: BlockKind.heading2, runs: [TextRun('سوابق شغلی')]),
      DocBlock(
        kind: BlockKind.bullet,
        runs: [TextRun('سمت …… در …… (از …… تا ……)')],
      ),
      DocBlock(
        kind: BlockKind.bullet,
        runs: [TextRun('سمت …… در …… (از …… تا ……)')],
      ),
      DocBlock(kind: BlockKind.heading2, runs: [TextRun('تحصیلات')]),
      DocBlock(
        kind: BlockKind.bullet,
        runs: [TextRun('مدرک …… در رشته …… از ……')],
      ),
      DocBlock(kind: BlockKind.heading2, runs: [TextRun('مهارت‌ها')]),
      DocBlock(kind: BlockKind.bullet, runs: [TextRun('……')]),
      DocBlock(kind: BlockKind.bullet, runs: [TextRun('……')]),
    ],
  ),
];
