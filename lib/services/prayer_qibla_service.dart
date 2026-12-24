import 'dart:math' as math;

enum PrayerCalcMethod {
  mwl('Muslim World League (MWL)', 18.0, 17.0),
  isna('ISNA (North America)', 15.0, 15.0),
  ummAlQura('Umm al-Qura (Makkah)', 18.5, 0.0, ishaFixedMinutes: 90),
  egyptian('Egyptian General Authority', 19.5, 17.5),
  karachi('Univ. of Islamic Sciences, Karachi', 18.0, 18.0),
  tehran('Inst. of Geophysics, Tehran', 17.7, 14.0);

  final String label;
  final double fajrAngle;
  final double ishaAngle;
  final int? ishaFixedMinutes;

  const PrayerCalcMethod(this.label, this.fajrAngle, this.ishaAngle, {this.ishaFixedMinutes});
}

class CityPreset {
  final String name;
  final double lat;
  final double lng;
  final double tzOffsetHours;

  const CityPreset(this.name, this.lat, this.lng, this.tzOffsetHours);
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

  DailyPrayerTimes({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.method,
    required this.hanafiAsr,
  });
}

/// Pure-Dart astronomical solar calculation for prayer times & Qibla great-circle bearing.
/// No invented values: calculated using documented solar declination / equation-of-time formulas.
class PrayerQiblaService {
  static const double kaabaLat = 21.4225;
  static const double kaabaLng = 39.8262;

  static const List<CityPreset> presets = [
    CityPreset('Makkah, Saudi Arabia', 21.4225, 39.8262, 3.0),
    CityPreset('Madinah, Saudi Arabia', 24.4672, 39.6112, 3.0),
    CityPreset('Srinagar, Kashmir', 34.0837, 74.7973, 5.5),
    CityPreset('New Delhi, India', 28.6139, 77.2090, 5.5),
    CityPreset('Mumbai, India', 19.0760, 72.8777, 5.5),
    CityPreset('Hyderabad, India', 17.3850, 78.4867, 5.5),
    CityPreset('Dhaka, Bangladesh', 23.8103, 90.4125, 6.0),
    CityPreset('Lahore, Pakistan', 31.5204, 74.3587, 5.0),
    CityPreset('Istanbul, Türkiye', 41.0082, 28.9784, 3.0),
    CityPreset('Cairo, Egypt', 30.0444, 31.2357, 2.0),
    CityPreset('Jakarta, Indonesia', -6.2088, 106.8456, 7.0),
    CityPreset('Kuala Lumpur, Malaysia', 3.1390, 101.6869, 8.0),
    CityPreset('London, UK', 51.5074, -0.1278, 0.0),
    CityPreset('New York, USA', 40.7128, -74.0060, -5.0),
  ];

  static double _deg2rad(double d) => d * math.pi / 180.0;
  static double _rad2deg(double r) => r * 180.0 / math.pi;

  /// Great-circle initial bearing (degrees clockwise from True North) toward the Kaaba.
  static double qiblaBearing(double lat, double lng) {
    final phi1 = _deg2rad(lat);
    final phi2 = _deg2rad(kaabaLat);
    final dLambda = _deg2rad(kaabaLng - lng);
    final y = math.sin(dLambda);
    final x = math.cos(phi1) * math.tan(phi2) - math.sin(phi1) * math.cos(dLambda);
    final brng = _rad2deg(math.atan2(y, x));
    return (brng + 360.0) % 360.0;
  }

  /// Great-circle distance in km to the Kaaba (Haversine formula).
  static double distanceToKaabaKm(double lat, double lng) {
    const r = 6371.0;
    final dLat = _deg2rad(kaabaLat - lat);
    final dLng = _deg2rad(kaabaLng - lng);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2rad(lat)) * math.cos(_deg2rad(kaabaLat)) * math.sin(dLng / 2) * math.sin(dLng / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  /// Calculates daily prayer times using NOAA solar equations.
  static DailyPrayerTimes calculate({
    required DateTime date,
    required double lat,
    required double lng,
    required double tzOffsetHours,
    PrayerCalcMethod method = PrayerCalcMethod.mwl,
    bool hanafiAsr = false,
  }) {
    final dayOfYear = date.difference(DateTime(date.year, 1, 1)).inDays + 1;
    final gamma = 2 * math.pi / 365.0 * (dayOfYear - 1);

    // Equation of time (minutes)
    final eqTime = 229.18 *
        (0.000075 +
            0.001868 * math.cos(gamma) -
            0.032077 * math.sin(gamma) -
            0.014615 * math.cos(2 * gamma) -
            0.040849 * math.sin(2 * gamma));

    // Solar declination (radians)
    final decl = 0.006918 -
        0.399912 * math.cos(gamma) +
        0.070257 * math.sin(gamma) -
        0.006758 * math.cos(2 * gamma) +
        0.000907 * math.sin(2 * gamma) -
        0.002697 * math.cos(3 * gamma) +
        0.00148 * math.sin(3 * gamma);

    final latRad = _deg2rad(lat);

    // Solar noon (local hours)
    final noon = 12.0 + tzOffsetHours - (lng / 15.0) - (eqTime / 60.0);

    double hourAngleForAltitude(double altDeg) {
      final cosH = (math.sin(_deg2rad(altDeg)) - math.sin(latRad) * math.sin(decl)) /
          (math.cos(latRad) * math.cos(decl));
      final clamped = cosH.clamp(-1.0, 1.0);
      return _rad2deg(math.acos(clamped)) / 15.0;
    }

    final fajr = noon - hourAngleForAltitude(-method.fajrAngle);
    final sunrise = noon - hourAngleForAltitude(-0.833);
    final dhuhr = noon + (2.0 / 60.0); // 2-min precaution after zenith

    // Asr altitude: acot(shadowFactor + tan(|lat - decl|))
    final factor = hanafiAsr ? 2.0 : 1.0;
    final asrAlt = _rad2deg(math.atan(1.0 / (factor + math.tan((latRad - decl).abs()))));
    final asr = noon + hourAngleForAltitude(asrAlt);

    final maghrib = noon + hourAngleForAltitude(-0.833);
    final isha = method.ishaFixedMinutes != null
        ? maghrib + (method.ishaFixedMinutes! / 60.0)
        : noon + hourAngleForAltitude(-method.ishaAngle);

    DateTime toDt(double hours) {
      final totalMins = (hours * 60).round();
      return DateTime(date.year, date.month, date.day).add(Duration(minutes: totalMins));
    }

    return DailyPrayerTimes(
      fajr: toDt(fajr),
      sunrise: toDt(sunrise),
      dhuhr: toDt(dhuhr),
      asr: toDt(asr),
      maghrib: toDt(maghrib),
      isha: toDt(isha),
      method: method,
      hanafiAsr: hanafiAsr,
    );
  }
}
