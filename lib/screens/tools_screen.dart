import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/hijri_service.dart';
import '../services/prayer_qibla_service.dart';
import '../theme/bayt_theme.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final now = DateTime.now();
    final hijri = HijriService.fromGregorian(now);
    final times = PrayerQiblaService.calculate(
      date: now,
      lat: state.selectedCity.lat,
      lng: state.selectedCity.lng,
      tzOffsetHours: state.selectedCity.tzOffsetHours,
      method: state.prayerMethod,
      hanafiAsr: state.hanafiAsr,
    );
    final qiblaDeg = PrayerQiblaService.qiblaBearing(state.selectedCity.lat, state.selectedCity.lng);
    final distKm = PrayerQiblaService.distanceToKaabaKm(state.selectedCity.lat, state.selectedCity.lng);

    String fmt(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(title: const Text('Calendar, Prayer & Qibla')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Hijri Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Hijri & Gregorian Calendar', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 8),
                  Text(hijri.formatAr(), textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 24, color: BaytColors.antiqueGold)),
                  Text('${hijri.formatEn()}  •  ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  const Text('Astronomical/tabular estimate. Local crescent sighting may vary by ±1–2 days.', style: TextStyle(fontSize: 11, color: BaytColors.neutralGrey)),
                ],
              ),
            ),
          ),

          // Location & Method selector
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Prayer Times (Astronomical Calculation)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<CityPreset>(
                    initialValue: state.selectedCity,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Location / City', isDense: true),
                    items: PrayerQiblaService.presets.map((c) => DropdownMenuItem(value: c, child: Text(c.name))).toList(),
                    onChanged: (v) {
                      if (v != null) state.setPrayerSettings(city: v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<PrayerCalcMethod>(
                    initialValue: state.prayerMethod,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Calculation Method', isDense: true),
                    items: PrayerCalcMethod.values.map((m) => DropdownMenuItem(value: m, child: Text(m.label, style: const TextStyle(fontSize: 13)))).toList(),
                    onChanged: (v) {
                      if (v != null) state.setPrayerSettings(method: v);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Hanafi Asr Calculation (2× shadow)'),
                    subtitle: const Text('Off = Shafi\'i / Maliki / Hanbali (1× shadow)'),
                    value: state.hanafiAsr,
                    onChanged: (v) => state.setPrayerSettings(hanafi: v),
                  ),
                  const Divider(),
                  _PrayerRow('Fajr', fmt(times.fajr)),
                  _PrayerRow('Sunrise (Shuruq)', fmt(times.sunrise)),
                  _PrayerRow('Dhuhr', fmt(times.dhuhr)),
                  _PrayerRow('Asr', fmt(times.asr)),
                  _PrayerRow('Maghrib', fmt(times.maghrib)),
                  _PrayerRow('Isha', fmt(times.isha)),
                  const SizedBox(height: 6),
                  const Text('Note: Conventions for twilight angles and Asr shadow vary across scholarly authorities.', style: TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey)),
                ],
              ),
            ),
          ),

          // Qibla Bearing Dial
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text('Qibla Direction (Great-Circle Bearing)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: 150,
                    height: 150,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 144,
                          height: 144,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: BaytColors.antiqueGold, width: 2),
                            color: BaytColors.deepEmerald.withValues(alpha: 0.06),
                          ),
                        ),
                        const Positioned(top: 6, child: Text('N', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                        const Positioned(bottom: 6, child: Text('S', style: TextStyle(fontSize: 11))),
                        const Positioned(right: 8, child: Text('E', style: TextStyle(fontSize: 11))),
                        const Positioned(left: 8, child: Text('W', style: TextStyle(fontSize: 11))),
                        Transform.rotate(
                          angle: qiblaDeg * math.pi / 180.0,
                          child: const Icon(Icons.navigation_rounded, size: 58, color: BaytColors.antiqueGold),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('${qiblaDeg.toStringAsFixed(1)}° from True North', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('${distKm.toStringAsFixed(0)} km to Kaaba (21.4225° N, 39.8262° E)', style: const TextStyle(fontSize: 12, color: BaytColors.neutralGrey)),
                  const SizedBox(height: 6),
                  const Text(
                    'Always verify against a calibrated physical compass or local masjid. Device magnetometer readings can be affected by magnetic interference.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey),
                  ),
                ],
              ),
            ),
          ),

          // Islamic Events
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Annual Islamic Calendar Reference', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 8),
                  ...HijriService.annualEvents.map((ev) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 72,
                              child: Text('${ev.day} ${HijriDate.monthNamesEn[ev.month - 1].split(' ').first}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: BaytColors.antiqueGold)),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(ev.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                  Text(ev.note, style: const TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  final String name;
  final String time;
  const _PrayerRow(this.name, this.time);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
          Text(time, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
