import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/hijri_service.dart';
import '../services/prayer_qibla_service.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_icon.dart';

class ToolsScreen extends StatefulWidget {
  const ToolsScreen({super.key});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  Timer? _tick;
  DateTime _now = DateTime.now();
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _fmt(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _fmtCountdown(Duration d) {
    final s = d.inSeconds.clamp(0, 86400);
    final hh = (s ~/ 3600).toString().padLeft(2, '0');
    final mm = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  int? _diffMinutes(DateTime calc, String? mosqueHm) {
    if (mosqueHm == null || !RegExp(r'^\d{1,2}:\d{2}$').hasMatch(mosqueHm.trim())) return null;
    final parts = mosqueHm.trim().split(':');
    final h = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    return (h * 60 + m) - (calc.hour * 60 + calc.minute);
  }

  Future<void> _detectGps(AppState state) async {
    setState(() => _locating = true);
    try {
      final fix = await PrayerNativeBridge.getCurrentLocation();
      if (fix != null) {
        final isKashmirOrIndia = fix.lat >= 6.0 && fix.lat <= 37.5 && fix.lng >= 68.0 && fix.lng <= 97.5;
        final tzOff = isKashmirOrIndia ? 5.5 : (DateTime.now().timeZoneOffset.inMinutes / 60.0);
        final tzName = isKashmirOrIndia ? 'Asia/Kolkata' : DateTime.now().timeZoneName;
        final preset = CityPreset(
          'GPS Location (${fix.lat.toStringAsFixed(3)}, ${fix.lng.toStringAsFixed(3)})',
          fix.lat,
          fix.lng,
          tzOff,
          tzName: tzName,
          defaultHanafi: isKashmirOrIndia,
        );
        await state.setPrayerSettings(city: preset, isCustomCity: true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Location updated: ${preset.coordLabel} • ${preset.tzLabel} (±${fix.accuracy.round()}m)')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('GPS unavailable: $e. Please select your locality manually below.')),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _openManualLocationDialog(AppState state) async {
    final nameCtrl = TextEditingController(text: state.selectedCity.name);
    final latCtrl = TextEditingController(text: state.selectedCity.lat.toStringAsFixed(4));
    final lngCtrl = TextEditingController(text: state.selectedCity.lng.toStringAsFixed(4));
    final tzCtrl = TextEditingController(text: state.selectedCity.tzOffsetHours.toString());
    final tzNameCtrl = TextEditingController(text: state.selectedCity.tzName);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Manual Coordinates & Timezone'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Locality Name (e.g. Kanipora, Budgam)', isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: latCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Latitude', isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: lngCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Longitude', isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: tzCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'UTC Offset Hours (e.g. 5.5 for IST)', isDense: true)),
              const SizedBox(height: 8),
              TextField(controller: tzNameCtrl, decoration: const InputDecoration(labelText: 'Timezone Name (e.g. Asia/Kolkata)', isDense: true)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final lat = double.tryParse(latCtrl.text.trim());
              final lng = double.tryParse(lngCtrl.text.trim());
              final tz = double.tryParse(tzCtrl.text.trim());
              if (lat == null || lng == null || tz == null) return;
              await state.setPrayerSettings(
                city: CityPreset(
                  nameCtrl.text.trim().isEmpty ? 'Custom Location' : nameCtrl.text.trim(),
                  lat.clamp(-65.0, 65.0),
                  lng.clamp(-180.0, 180.0),
                  tz.clamp(-12.0, 14.0),
                  tzName: tzNameCtrl.text.trim().isEmpty ? 'Local' : tzNameCtrl.text.trim(),
                  defaultHanafi: true,
                ),
                isCustomCity: true,
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _openOffsetsDialog(AppState state) async {
    final fCtrl = TextEditingController(text: '${state.prayerOffsets.fajr}');
    final sCtrl = TextEditingController(text: '${state.prayerOffsets.sunrise}');
    final dCtrl = TextEditingController(text: '${state.prayerOffsets.dhuhr}');
    final aCtrl = TextEditingController(text: '${state.prayerOffsets.asr}');
    final mCtrl = TextEditingController(text: '${state.prayerOffsets.maghrib}');
    final iCtrl = TextEditingController(text: '${state.prayerOffsets.isha}');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Manual Minute Adjustments (±60 min)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Align calculated timings with your local masjid timetable.', style: TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
              const SizedBox(height: 8),
              for (final e in [('Fajr', fCtrl), ('Sunrise', sCtrl), ('Dhuhr', dCtrl), ('Asr', aCtrl), ('Maghrib', mCtrl), ('Isha', iCtrl)])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: TextField(controller: e.$2, keyboardType: const TextInputType.numberWithOptions(signed: true), decoration: InputDecoration(labelText: '${e.$1} offset (min)', isDense: true)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await state.setPrayerSettings(offsets: const PrayerMinuteOffsets());
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Reset'),
          ),
          FilledButton(
            onPressed: () async {
              await state.setPrayerSettings(
                offsets: PrayerMinuteOffsets(
                  fajr: int.tryParse(fCtrl.text.trim()) ?? 0,
                  sunrise: int.tryParse(sCtrl.text.trim()) ?? 0,
                  dhuhr: int.tryParse(dCtrl.text.trim()) ?? 0,
                  asr: int.tryParse(aCtrl.text.trim()) ?? 0,
                  maghrib: int.tryParse(mCtrl.text.trim()) ?? 0,
                  isha: int.tryParse(iCtrl.text.trim()) ?? 0,
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  Future<void> _openMosqueCompareDialog(AppState state) async {
    final ctrls = {
      for (final p in ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'])
        p: TextEditingController(text: state.mosqueTimes[p] ?? ''),
    };
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Compare with Local Mosque Timetable'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Enter 24-hour HH:MM times (e.g. 06:10, 15:50) to see minute differences next to calculated values.', style: TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
              const SizedBox(height: 8),
              ...ctrls.entries.map((e) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: TextField(controller: e.value, decoration: InputDecoration(labelText: 'Masjid ${e.key} (HH:MM)', isDense: true)),
                  )),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await state.setPrayerSettings(mosque: {});
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Clear'),
          ),
          FilledButton(
            onPressed: () async {
              final map = <String, String>{};
              ctrls.forEach((k, c) {
                if (c.text.trim().isNotEmpty) map[k] = c.text.trim();
              });
              await state.setPrayerSettings(mosque: map);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final hijri = HijriService.fromGregorian(_now);
    final times = state.currentPrayerTimes(date: _now);
    final (currName, nextName, nextTime, remaining) = times.currentAndNext(_now);
    final qiblaDeg = PrayerQiblaService.qiblaBearing(state.selectedCity.lat, state.selectedCity.lng);
    final distKm = PrayerQiblaService.distanceToKaabaKm(state.selectedCity.lat, state.selectedCity.lng);
    final matchedPreset = PrayerQiblaService.presets.where((c) => c.name == state.selectedCity.name).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Calendar, Prayer & Qibla')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Unconfigured Location Warning
          if (!state.locationConfigured)
            Card(
              color: BaytColors.pending.withValues(alpha: 0.14),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const BaytIcon(Icons.info_outline_rounded, color: BaytColors.pending, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Please confirm your locality below or tap Detect GPS so prayer timings match your exact area (never using a random default).',
                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Live Current / Next Prayer Countdown Hero Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [BaytColors.darkForest, BaytColors.deepEmerald]),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Current: $currName', style: const TextStyle(color: Color(0xFFDCE5DF), fontSize: 12.5)),
                        Text('Next: $nextName at ${_fmt(nextTime)}', style: const TextStyle(color: BaytColors.lightGold, fontSize: 19, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Remaining', style: TextStyle(color: Color(0xFFBAC8C2), fontSize: 10.5)),
                        Text(_fmtCountdown(remaining), style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('${state.selectedCity.name} • ${state.selectedCity.tzLabel}', style: const TextStyle(color: Color(0xFFDCE5DF), fontSize: 11.5, fontWeight: FontWeight.w600)),
                Text('${state.selectedCity.coordLabel} • ${state.hanafiAsr ? "Hanafi Asr (2×)" : "Standard/Shafi'i Asr (1×)"}', style: const TextStyle(color: Color(0xFFBAC8C2), fontSize: 10.5)),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Hijri Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Hijri & Gregorian Calendar', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 4),
                  Text(hijri.formatAr(), textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 22, color: BaytColors.antiqueGold)),
                  Text('${hijri.formatEn()}  •  ${_now.year}-${_now.month.toString().padLeft(2, '0')}-${_now.day.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const Text('Tabular estimate; local crescent sighting may vary by ±1–2 days.', style: TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey)),
                ],
              ),
            ),
          ),

          // Location & Prayer Timetable Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Prayer Times & Local Accuracy', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          icon: _locating
                              ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                              : const BaytIcon(Icons.explore_rounded, size: 17),
                          label: const Text('Detect GPS'),
                          onPressed: _locating ? null : () => _detectGps(state),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const BaytIcon(Icons.tune_rounded, size: 17),
                          label: const Text('Manual Lat/Lng'),
                          onPressed: () => _openManualLocationDialog(state),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<CityPreset>(
                    initialValue: matchedPreset,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Select Locality / City (Kashmir, India & Global)', isDense: true),
                    items: PrayerQiblaService.presets
                        .map((c) => DropdownMenuItem(value: c, child: Text('${c.name} (${c.tzName})', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        state.setPrayerSettings(city: v, hanafi: v.defaultHanafi);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<PrayerCalcMethod>(
                    initialValue: state.prayerMethod,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Calculation Authority / Method', isDense: true),
                    items: PrayerCalcMethod.values
                        .map((m) => DropdownMenuItem(value: m, child: Text(m.label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) state.setPrayerSettings(method: v);
                    },
                  ),
                  if (state.prayerMethod == PrayerCalcMethod.custom) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Fajr Angle: ${state.customFajrAngle.toStringAsFixed(1)}°', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                              Slider(value: state.customFajrAngle, min: 10, max: 22, divisions: 24, onChanged: (v) => state.setPrayerSettings(fajrAngle: v)),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Isha Angle: ${state.customIshaAngle.toStringAsFixed(1)}°', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                              Slider(value: state.customIshaAngle, min: 10, max: 22, divisions: 24, onChanged: (v) => state.setPrayerSettings(ishaAngle: v)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  DropdownButtonFormField<HighLatitudeRule>(
                    initialValue: state.highLatRule,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'High-Latitude Adjustment', isDense: true),
                    items: HighLatitudeRule.values
                        .map((r) => DropdownMenuItem(value: r, child: Text(r.label, style: const TextStyle(fontSize: 12.5))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) state.setPrayerSettings(highLat: v);
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Hanafi Asr Calculation (2× shadow)', style: TextStyle(fontSize: 13.5)),
                    subtitle: const Text("Off = Standard / Shafi'i / Maliki / Hanbali (1× shadow)", style: TextStyle(fontSize: 11.5)),
                    value: state.hanafiAsr,
                    onChanged: (v) => state.setPrayerSettings(hanafi: v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Prayer Time Notifications (Android Alerts)', style: TextStyle(fontSize: 13.5)),
                    subtitle: const Text('Schedules alerts using this corrected & adjusted timetable', style: TextStyle(fontSize: 11.5)),
                    value: state.prayerNotificationsEnabled,
                    onChanged: (v) async {
                      final messenger = ScaffoldMessenger.of(context);
                      await state.setPrayerSettings(notificationsEnabled: v);
                      if (mounted) {
                        messenger.showSnackBar(
                          SnackBar(content: Text(v ? 'Prayer notifications scheduled for ${state.selectedCity.name}.' : 'Prayer notifications cancelled.')),
                        );
                      }
                    },
                  ),
                  const Divider(),
                  ...times.ordered.map((e) {
                    final active = e.$1 == currName;
                    final masjid = state.mosqueTimes[e.$1];
                    final diff = _diffMinutes(e.$2, masjid);
                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: active ? BaytColors.antiqueGold.withValues(alpha: 0.16) : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(active ? '${e.$1} (Now)' : e.$1, style: TextStyle(fontSize: 14, fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
                          Row(
                            children: [
                              if (masjid != null && masjid.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(right: 10),
                                  child: Text(
                                    'Masjid: $masjid${diff != null ? " (${diff >= 0 ? "+$diff" : "$diff"}m)" : ""}',
                                    style: const TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey),
                                  ),
                                ),
                              Text(_fmt(e.$2), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: active ? BaytColors.antiqueGold : null)),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _openOffsetsDialog(state),
                          child: const Text('Minute Offsets', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _openMosqueCompareDialog(state),
                          child: const Text('Compare Masjid', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Calculated via Jean Meeus / PrayTimes solar position (Fajr/Isha verified within 0–1 min vs AlAdhan for Srinagar, Budgam & Kanipora). Verify against your local masjid timetable.',
                    style: TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey),
                  ),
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
                          child: const BaytIcon(Icons.navigation_rounded, size: 58, color: BaytColors.antiqueGold),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('${qiblaDeg.toStringAsFixed(1)}° from True North', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('${distKm.toStringAsFixed(0)} km to Kaaba (21.4225° N, 39.8262° E)', style: const TextStyle(fontSize: 12, color: BaytColors.neutralGrey)),
                  const SizedBox(height: 6),
                  const Text(
                    'Always verify against a calibrated physical compass or local masjid. Device magnetometers can be affected by magnetic interference.',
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
