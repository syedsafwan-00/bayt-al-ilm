import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../l10n/app_languages.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import 'admin_screen.dart';
import 'downloads_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = ContentRepository.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings, Languages & Attribution')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Appearance
          Card(
            child: SwitchListTile(
              title: const Text('Dark Theme (Nocturnal Library)'),
              subtitle: const Text('Deep forest emerald & antique gold palette'),
              value: state.themeMode == ThemeMode.dark,
              onChanged: (_) => state.toggleTheme(),
            ),
          ),

          // Independent Multilingual Controls (Part 3)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Independent Language Preferences (13 Languages)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 4),
                  const Text('Select languages independently for each content domain. Sacred texts never use AI translation fallbacks.', style: TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: state.uiLang,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Application Interface Language', isDense: true),
                    items: AppLanguages.all
                        .map((l) => DropdownMenuItem(value: l.code, child: Text('${l.nameEn} (${l.nativeName})${l.isRtl ? ' • RTL' : ''}')))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) state.setUiLang(v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: state.quranTrans1,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Quran Translation 1', isDense: true),
                    items: repo.translationCatalog
                        .map((t) => DropdownMenuItem(
                              value: t.id,
                              child: Text('${t.language} — ${t.translator}${t.bundledOffline ? '' : ' (Unavailable)'}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) state.setQuranTrans1(v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: state.quranTrans2,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Quran Translation 2 (Simultaneous Triple View)', isDense: true),
                    items: [
                      const DropdownMenuItem(value: 'none', child: Text('Off')),
                      ...repo.translationCatalog.map((t) => DropdownMenuItem(
                            value: t.id,
                            child: Text('${t.language} — ${t.translator}${t.bundledOffline ? '' : ' (Unavailable)'}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                          )),
                    ],
                    onChanged: (v) {
                      if (v != null) state.setQuranTrans2(v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: state.tafsirSlug,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Default Tafsir Language / Edition', isDense: true),
                    items: repo.tafsirCatalog
                        .map((t) => DropdownMenuItem(value: t.slug, child: Text('${t.title} (${t.language.toUpperCase()})', style: const TextStyle(fontSize: 13))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) state.setLanguagePref('tafsir_slug', v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: state.hadithLang,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Hadith Translation Preference', isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'en', child: Text('English + Arabic (Bundled offline)')),
                      DropdownMenuItem(value: 'ar', child: Text('Arabic Original Only')),
                    ],
                    onChanged: (v) {
                      if (v != null) state.setLanguagePref('hadith_lang', v);
                    },
                  ),
                ],
              ),
            ),
          ),

          // Privacy & Guest Account
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Guest Mode & Privacy Controls', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 4),
                  const Text('All core features work offline in guest mode with zero registration required. Tracking data stays strictly on your device.', style: TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable Personal Learning Tracking'),
                    value: state.trackingEnabled,
                    onChanged: (v) => state.setTrackingPref(global: v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Track Quran Reading'),
                    value: state.trackQuran,
                    onChanged: state.trackingEnabled ? (v) => state.setTrackingPref(quran: v) : null,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Track Hadith Reading'),
                    value: state.trackHadith,
                    onChanged: state.trackingEnabled ? (v) => state.setTrackingPref(hadith: v) : null,
                  ),
                ],
              ),
            ),
          ),

          // Shortcuts
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_download_outlined),
                  title: const Text('Offline Download Manager'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen())),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.admin_panel_settings_outlined),
                  title: const Text('Verification Manifest & Editorial Admin'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminScreen())),
                ),
              ],
            ),
          ),

          // Mandatory Tanzil CC BY 3.0 Attribution Block
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Primary Source Attribution & Copyright', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 8),
                  SelectableText(
                    repo.tanzilCopyrightHeader,
                    style: const TextStyle(fontSize: 10.5, fontFamily: 'monospace', height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
