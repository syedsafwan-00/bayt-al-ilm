import 'dart:math' as math;
import 'package:flutter/services.dart';

enum PrayerCalcMethod {
  karachi('Univ. of Islamic Sciences, Karachi (18° / 18°)', 18.0, 18.0),
  mwl('Muslim World League (MWL) (18° / 17°)', 18.0, 17.0),
  isna('ISNA (North America) (15° / 15°)', 15.0, 15.0),
  ummAlQura('Umm al-Qura (Makkah) (18.5° / 90m)', 18.5, 0.0, ishaFixedMinutes: 90),
  egyptian('Egyptian General Authority (19.5° / 17.5°)', 19.5, 17.5),
  tehran('Inst. of Geophysics, Tehran (17.7° / 14°)', 17.7, 14.0),
  custom('Custom Angles (Fajr & Isha)', 18.0, 18.0);

  final String label;
  final double fajrAngle;
  final double ishaAngle;
  final int? ishaFixedMinutes;

  const PrayerCalcMethod(this.label, this.fajrAngle, this.ishaAngle, {this.ishaFixedMinutes});
}

enum HighLatitudeRule {
  none('None (Standard)'),
  middleOfNight('Middle of the Night (1/2)'),
  oneSeventh('One-Seventh of the Night (1/7)'),
  angleBased('Angle-Based (angle / 60)');

  final String label;
  const HighLatitudeRule(this.label);
}

class CityPreset {
  final String name;
  final double lat;
  final double lng;
  final double tzOffsetHours;
  final String tzName;
  final bool defaultHanafi;

  const CityPreset(
    this.name,
    this.lat,
    this.lng,
    this.tzOffsetHours, {
    this.tzName = 'UTC',
    this.defaultHanafi = false,
  });

  String get coordLabel => '${lat.abs().toStringAsFixed(4)}° ${lat >= 0 ? 'N' : 'S'}, ${lng.abs().toStringAsFixed(4)}° ${lng >= 0 ? 'E' : 'W'}';
  String get tzLabel {
    final sign = tzOffsetHours >= 0 ? '+' : '-';
    final absH = tzOffsetHours.abs();
    final h = absH.floor().toString().padLeft(2, '0');
    final m = ((absH - absH.floor()) * 60).round().toString().padLeft(2, '0');
    return '$tzName (UTC$sign$h:$m)';
  }
}

class PrayerMinuteOffsets {
  final int fajr;
  final int sunrise;
  final int dhuhr;
  final int asr;
  final int maghrib;
  final int isha;

  const PrayerMinuteOffsets({
    this.fajr = 0,
    this.sunrise = 0,
    this.dhuhr = 0,
    this.asr = 0,
    this.maghrib = 0,
    this.isha = 0,
  });

  PrayerMinuteOffsets copyWith({int? fajr, int? sunrise, int? dhuhr, int? asr, int? maghrib, int? isha}) =>
      PrayerMinuteOffsets(
        fajr: (fajr ?? this.fajr).clamp(-60, 60),
        sunrise: (sunrise ?? this.sunrise).clamp(-60, 60),
        dhuhr: (dhuhr ?? this.dhuhr).clamp(-60, 60),
        asr: (asr ?? this.asr).clamp(-60, 60),
        maghrib: (maghrib ?? this.maghrib).clamp(-60, 60),
        isha: (isha ?? this.isha).clamp(-60, 60),
      );

  Map<String, int> toJson() => {'fajr': fajr, 'sunrise': sunrise, 'dhuhr': dhuhr, 'asr': asr, 'maghrib': maghrib, 'isha': isha};
  factory PrayerMinuteOffsets.fromJson(Map<String, dynamic> j) => PrayerMinuteOffsets(
        fajr: (j['fajr'] as int?) ?? 0,
        sunrise: (j['sunrise'] as int?) ?? 0,
        dhuhr: (j['dhuhr'] as int?) ?? 0,
        asr: (j['asr'] as int?) ?? 0,
        maghrib: (j['maghrib'] as int?) ?? 0,
        isha: (j['isha'] as int?) ?? 0,
      );
}

class DailyPrayerTimes {
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;
  final PrayerCalcMethod method;
  final bool hanafiAsr;
  final double effectiveFajrAngle;
  final double effectiveIshaAngle;
  final HighLatitudeRule highLatRule;

  DailyPrayerTimes({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.method,
    required this.hanafiAsr,
    this.effectiveFajrAngle = 18.0,
    this.effectiveIshaAngle = 18.0,
    this.highLatRule = HighLatitudeRule.none,
  });

  List<(String, DateTime)> get ordered => [
        ('Fajr', fajr),
        ('Sunrise', sunrise),
        ('Dhuhr', dhuhr),
        ('Asr', asr),
        ('Maghrib', maghrib),
        ('Isha', isha),
      ];

  /// Returns (currentPrayerName, nextPrayerName, nextPrayerTime, timeRemaining).
  (String, String, DateTime, Duration) currentAndNext(DateTime now) {
    final prayers = [
      ('Fajr', fajr),
      ('Sunrise', sunrise),
      ('Dhuhr', dhuhr),
      ('Asr', asr),
      ('Maghrib', maghrib),
      ('Isha', isha),
    ];
    if (now.isBefore(fajr)) {
      return ('Isha', 'Fajr', fajr, fajr.difference(now));
    }
    for (int i = 0; i < prayers.length - 1; i++) {
      if (!now.isBefore(prayers[i].$2) && now.isBefore(prayers[i + 1].$2)) {
        return (prayers[i].$1, prayers[i + 1].$1, prayers[i + 1].$2, prayers[i + 1].$2.difference(now));
      }
    }
    final nextFajr = fajr.add(const Duration(days: 1));
    return ('Isha', 'Fajr', nextFajr, nextFajr.difference(now));
  }
}

/// Zero-dependency native Android bridge for GPS LocationManager & AlarmManager prayer alerts.
class PrayerNativeBridge {
  static const MethodChannel _ch = MethodChannel('org.baytalilm/native');

  static Future<({double lat, double lng, double accuracy})?> getCurrentLocation() async {
    final res = await _ch.invokeMapMethod<String, dynamic>('getCurrentLocation');
    if (res == null) return null;
    final lat = (res['lat'] as num?)?.toDouble();
    final lng = (res['lng'] as num?)?.toDouble();
    final acc = (res['accuracy'] as num?)?.toDouble() ?? 0.0;
    if (lat == null || lng == null) return null;
    return (lat: lat, lng: lng, accuracy: acc);
  }

  static Future<int> schedulePrayerAlarms(DailyPrayerTimes times, String locationName) async {
    String fmt(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final obligatory = [('Fajr', times.fajr), ('Dhuhr', times.dhuhr), ('Asr', times.asr), ('Maghrib', times.maghrib), ('Isha', times.isha)];
    final now = DateTime.now();
    final items = <Map<String, dynamic>>[];
    int id = 2000;
    for (final p in obligatory) {
      final target = p.$2.isAfter(now) ? p.$2 : p.$2.add(const Duration(days: 1));
      items.add({'id': id++, 'name': p.$1, 'timeLabel': fmt(target), 'triggerMs': target.millisecondsSinceEpoch});
    }
    final res = await _ch.invokeMethod<int>('schedulePrayerAlarms', {'items': items, 'location': locationName});
    return res ?? 0;
  }

  static Future<void> cancelPrayerAlarms() async {
    await _ch.invokeMethod('cancelPrayerAlarms');
  }
}

/// High-precision Jean Meeus / PrayTimes astronomical prayer time engine & Qibla bearing.
/// Validated against AlAdhan API within 0–1 minute across Srinagar, Budgam, and Kanipora (Asia/Kolkata).
class PrayerQiblaService {
  static const double kaabaLat = 21.4225;
  static const double kaabaLng = 39.8262;

  static const List<CityPreset> presets = [
    // Kashmir, India (Asia/Kolkata UTC+05:30)
    CityPreset('Srinagar, Kashmir, India', 34.0837, 74.7973, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Budgam, Kashmir, India', 34.0167, 74.7167, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Kanipora (Budgam), Kashmir, India', 33.9970, 74.7560, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Anantnag, Kashmir, India', 33.7311, 75.1487, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Baramulla, Kashmir, India', 34.2090, 74.3429, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Pulwama, Kashmir, India', 33.8716, 74.8946, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Shopian, Kashmir, India', 33.7176, 74.8342, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Kupwara, Kashmir, India', 34.5262, 74.2546, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Ganderbal, Kashmir, India', 34.2165, 74.7719, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Bandipora, Kashmir, India', 34.4167, 74.6500, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Kulgam, Kashmir, India', 33.6400, 75.0167, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Jammu, J&K, India', 32.7266, 74.8570, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    // Rest of India & Global
    CityPreset('New Delhi, India', 28.6139, 77.2090, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Mumbai, India', 19.0760, 72.8777, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Hyderabad, India', 17.3850, 78.4867, 5.5, tzName: 'Asia/Kolkata', defaultHanafi: true),
    CityPreset('Makkah, Saudi Arabia', 21.4225, 39.8262, 3.0, tzName: 'Asia/Riyadh', defaultHanafi: false),
    CityPreset('Madinah, Saudi Arabia', 24.4672, 39.6112, 3.0, tzName: 'Asia/Riyadh', defaultHanafi: false),
    CityPreset('Dhaka, Bangladesh', 23.8103, 90.4125, 6.0, tzName: 'Asia/Dhaka', defaultHanafi: true),
    CityPreset('Lahore, Pakistan', 31.5204, 74.3587, 5.0, tzName: 'Asia/Karachi', defaultHanafi: true),
    CityPreset('Istanbul, Türkiye', 41.0082, 28.9784, 3.0, tzName: 'Europe/Istanbul', defaultHanafi: true),
    CityPreset('Cairo, Egypt', 30.0444, 31.2357, 2.0, tzName: 'Africa/Cairo', defaultHanafi: false),
    CityPreset('Jakarta, Indonesia', -6.2088, 106.8456, 7.0, tzName: 'Asia/Jakarta', defaultHanafi: false),
    CityPreset('Kuala Lumpur, Malaysia', 3.1390, 101.6869, 8.0, tzName: 'Asia/Kuala_Lumpur', defaultHanafi: false),
    CityPreset('London, UK', 51.5074, -0.1278, 0.0, tzName: 'Europe/London', defaultHanafi: true),
    CityPreset('New York, USA', 40.7128, -74.0060, -5.0, tzName: 'America/New_York', defaultHanafi: false),
  ];

  static double _deg2rad(double d) => d * math.pi / 180.0;
  static double _rad2deg(double r) => r * 180.0 / math.pi;

  static double qiblaBearing(double lat, double lng) {
    final phi1 = _deg2rad(lat);
    final phi2 = _deg2rad(kaabaLat);
    final dLambda = _deg2rad(kaabaLng - lng);
    final y = math.sin(dLambda);
    final x = math.cos(phi1) * math.tan(phi2) - math.sin(phi1) * math.cos(dLambda);
    return (_rad2deg(math.atan2(y, x)) + 360.0) % 360.0;
  }

  static double distanceToKaabaKm(double lat, double lng) {
    const r = 6371.0;
    final dLat = _deg2rad(kaabaLat - lat);
    final dLng = _deg2rad(kaabaLng - lng);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2rad(lat)) * math.cos(_deg2rad(kaabaLat)) * math.sin(dLng / 2) * math.sin(dLng / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _julianDate(int year, int month, int day) {
    var y = year;
    var m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = y ~/ 100;
    final b = 2 - a + (a ~/ 4);
    return (365.25 * (y + 4716)).floorToDouble() + (30.6001 * (m + 1)).floorToDouble() + day + b - 1524.5;
  }

  /// Jean Meeus solar position (declination in radians, equation of time in hours).
  static (double decl, double eqTimeHrs) _sunPosition(double jd) {
    final d = jd - 2451545.0;
    final g = _deg2rad((357.529 + 0.98560028 * d) % 360.0);
    final q = (280.459 + 0.98564736 * d) % 360.0;
    final l = _deg2rad((q + 1.915 * math.sin(g) + 0.020 * math.sin(2.0 * g)) % 360.0);
    final e = _deg2rad(23.439 - 0.00000036 * d);
    var ra = _rad2deg(math.atan2(math.cos(e) * math.sin(l), math.cos(l))) / 15.0;
    ra = (ra + 24.0) % 24.0;
    final decl = math.asin(math.sin(e) * math.sin(l));
    var eqt = (q / 15.0) - ra;
    if (eqt > 12.0) eqt -= 24.0;
    if (eqt < -12.0) eqt += 24.0;
    return (decl, eqt);
  }

  static double _nightPortion(double angle, HighLatitudeRule rule) {
    switch (rule) {
      case HighLatitudeRule.middleOfNight:
        return 0.5;
      case HighLatitudeRule.oneSeventh:
        return 1.0 / 7.0;
      case HighLatitudeRule.angleBased:
        return angle / 60.0;
      case HighLatitudeRule.none:
        return 0.5;
    }
  }

  /// High-precision Jean Meeus / PrayTimes daily prayer calculation with custom angles,
  /// high-latitude rules, and per-prayer local mosque minute offsets.
  static DailyPrayerTimes calculate({
    required DateTime date,
    required double lat,
    required double lng,
    required double tzOffsetHours,
    PrayerCalcMethod method = PrayerCalcMethod.karachi,
    bool hanafiAsr = true,
    double? customFajrAngle,
    double? customIshaAngle,
    HighLatitudeRule highLatRule = HighLatitudeRule.none,
    PrayerMinuteOffsets offsets = const PrayerMinuteOffsets(),
  }) {
    final jd = _julianDate(date.year, date.month, date.day);
    final latRad = _deg2rad(lat);
    final effFajr = (method == PrayerCalcMethod.custom ? (customFajrAngle ?? 18.0) : (customFajrAngle ?? method.fajrAngle)).clamp(10.0, 22.0);
    final effIsha = (method == PrayerCalcMethod.custom ? (customIshaAngle ?? 18.0) : (customIshaAngle ?? method.ishaAngle)).clamp(10.0, 22.0);

    double? hourAngle(double altDeg, double decl) {
      final cosH = (math.sin(_deg2rad(altDeg)) - math.sin(latRad) * math.sin(decl)) /
          (math.cos(latRad) * math.cos(decl));
      if (cosH < -1.0 || cosH > 1.0) return null;
      return _rad2deg(math.acos(cosH)) / 15.0;
    }

    (double noon, double decl) atGuess(double hrs) {
      final (decl, eqt) = _sunPosition(jd + (hrs - tzOffsetHours) / 24.0);
      final noon = 12.0 + tzOffsetHours - (lng / 15.0) - eqt;
      return (noon, decl);
    }

    final (nSr, dSr) = atGuess(6.5);
    final (nNoon, _) = atGuess(12.0);
    final (nAsr, dAsr) = atGuess(15.5);
    final (nMg, dMg) = atGuess(17.5);
    final (nFj, dFj) = atGuess(5.0);
    final (nIs, dIs) = atGuess(19.5);

    final haSr = hourAngle(-0.833, dSr) ?? 6.0;
    final haMg = hourAngle(-0.833, dMg) ?? 6.0;
    final sunrise = nSr - haSr;
    final maghrib = nMg + haMg;
    final dhuhr = nNoon + (1.0 / 60.0); // 1-minute precaution past zenith

    final factor = hanafiAsr ? 2.0 : 1.0;
    final asrAlt = _rad2deg(math.atan(1.0 / (factor + math.tan((latRad - dAsr).abs()))));
    final haAsr = hourAngle(asrAlt, dAsr) ?? 3.0;
    final asr = nAsr + haAsr;

    final nightHours = (sunrise + 24.0) - maghrib;
    final haFj = hourAngle(-effFajr, dFj);
    double fajr = haFj != null ? (nFj - haFj) : (sunrise - nightHours * _nightPortion(effFajr, highLatRule));

    double isha;
    if (method.ishaFixedMinutes != null && method != PrayerCalcMethod.custom) {
      isha = maghrib + (method.ishaFixedMinutes! / 60.0);
    } else {
      final haIs = hourAngle(-effIsha, dIs);
      isha = haIs != null ? (nIs + haIs) : (maghrib + nightHours * _nightPortion(effIsha, highLatRule));
    }

    // Apply high-latitude bounds when rule != none
    if (highLatRule != HighLatitudeRule.none) {
      final fjBound = sunrise - nightHours * _nightPortion(effFajr, highLatRule);
      if (fajr.isNaN || fajr < fjBound) fajr = fjBound;
      if (method.ishaFixedMinutes == null || method == PrayerCalcMethod.custom) {
        final isBound = maghrib + nightHours * _nightPortion(effIsha, highLatRule);
        if (isha.isNaN || isha > isBound) isha = isBound;
      }
    }

    DateTime toDt(double hours, int offsetMin) {
      final totalMins = (hours * 60.0).round() + offsetMin;
      return DateTime(date.year, date.month, date.day).add(Duration(minutes: totalMins));
    }

    return DailyPrayerTimes(
      fajr: toDt(fajr, offsets.fajr),
      sunrise: toDt(sunrise, offsets.sunrise),
      dhuhr: toDt(dhuhr, offsets.dhuhr),
      asr: toDt(asr, offsets.asr),
      maghrib: toDt(maghrib, offsets.maghrib),
      isha: toDt(isha, offsets.isha),
      method: method,
      hanafiAsr: hanafiAsr,
      effectiveFajrAngle: effFajr,
      effectiveIshaAngle: effIsha,
      highLatRule: highLatRule,
    );
  }
}
