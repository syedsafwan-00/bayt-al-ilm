class HijriDate {
  final int year;
  final int month;
  final int day;

  const HijriDate(this.year, this.month, this.day);

  static const List<String> monthNamesEn = [
    'Muharram',
    'Safar',
    'Rabi\' al-Awwal',
    'Rabi\' al-Thani',
    'Jumada al-Ula',
    'Jumada al-Akhirah',
    'Rajab',
    'Sha\'ban',
    'Ramadan',
    'Shawwal',
    'Dhu al-Qi\'dah',
    'Dhu al-Hijjah',
  ];

  static const List<String> monthNamesAr = [
    'مُحَرَّم',
    'صَفَر',
    'رَبِيع الأَوَّل',
    'رَبِيع الثَّانِي',
    'جُمَادَى الأُولَى',
    'جُمَادَى الآخِرَة',
    'رَجَب',
    'شَعْبَان',
    'رَمَضَان',
    'شَوَّال',
    'ذُو القَعْدَة',
    'ذُو الحِجَّة',
  ];

  String get monthNameEn => monthNamesEn[(month - 1).clamp(0, 11)];
  String get monthNameAr => monthNamesAr[(month - 1).clamp(0, 11)];

  String formatEn() => '$day $monthNameEn $year AH';
  String formatAr() => '$day $monthNameAr $year هـ';
}

class IslamicEvent {
  final int month;
  final int day;
  final String name;
  final String note;

  const IslamicEvent(this.month, this.day, this.name, this.note);
}

/// Tabular / Kuwaiti astronomical Hijri conversion.
/// Always accompanied by disclaimer that local moon-sighting may differ by ±1–2 days.
class HijriService {
  static const List<IslamicEvent> annualEvents = [
    IslamicEvent(1, 1, 'Islamic New Year (Ras al-Sanah)', 'Beginning of the Hijri lunar year.'),
    IslamicEvent(1, 10, 'Day of Ashura', 'Recommended voluntary fast; commemorates deliverance of Prophet Musa (peace be upon him).'),
    IslamicEvent(3, 12, 'Mawlid date (widely observed)', '12 Rabi\' al-Awwal; scholarly views differ regarding formal celebration.'),
    IslamicEvent(7, 27, 'Isra\' and Mi\'raj (traditional date)', 'Historical commemoration; exact date subject to differing reports.'),
    IslamicEvent(8, 15, 'Mid-Sha\'ban', 'Middle night of Sha\'ban; varying scholarly positions on specific practices.'),
    IslamicEvent(9, 1, 'Start of Ramadan', 'Obligatory month of fasting and Quranic reflection (subject to crescent sighting).'),
    IslamicEvent(9, 27, 'Laylat al-Qadr (commonly sought)', 'Quran specifies the last ten odd nights of Ramadan (97:1–5).'),
    IslamicEvent(10, 1, 'Eid al-Fitr', 'Festival marking the completion of Ramadan fasting.'),
    IslamicEvent(12, 9, 'Day of Arafah', 'Peak of Hajj pilgrimage; recommended fast for non-pilgrims.'),
    IslamicEvent(12, 10, 'Eid al-Adha', 'Festival of Sacrifice concluding the core rites of Hajj.'),
  ];

  static HijriDate fromGregorian(DateTime date) {
    final jd = _gregorianToJd(date.year, date.month, date.day);
    return _jdToHijri(jd);
  }

  static int _gregorianToJd(int year, int month, int day) {
    int y = year;
    int m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (y + 4716)).floor() + (30.6001 * (m + 1)).floor() + day + b - 1524;
  }

  static HijriDate _jdToHijri(int jd) {
    int l = jd - 1948440 + 10632;
    final n = ((l - 1) / 10631).floor();
    l = l - 10631 * n + 354;
    final j = (((10985 - l) / 5316).floor()) * (((50 * l) / 17719).floor()) +
        ((l / 5670).floor()) * (((43 * l) / 15238).floor());
    l = l -
        (((30 - j) / 15).floor()) * (((17719 * j) / 50).floor()) -
        ((j / 16).floor()) * (((15238 * j) / 43).floor()) +
        29;
    final month = ((24 * l) / 709).floor();
    final day = l - ((709 * month) / 24).floor();
    final year = 30 * n + j - 30;
    return HijriDate(year, month.clamp(1, 12), day.clamp(1, 30));
  }
}
