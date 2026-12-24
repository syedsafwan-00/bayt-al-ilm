import 'package:material_ui/material_ui.dart';
import '../models/provenance.dart';
import '../services/content_repository.dart';
import '../services/download_manager.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Offline Download Manager')),
      body: ListenableBuilder(
        listenable: DownloadManager.instance,
        builder: (_, _) {
          final dm = DownloadManager.instance;
          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pre-Bundled Offline Core (~5.5 MB)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                      SizedBox(height: 6),
                      Text(
                        '✓ Complete Tanzil Uthmani Quran (114 Surahs / 6,236 Ayahs)\n'
                        '✓ 12 Full Quran Translations (EN×2, UR, HI, FA, TR, ID, FR, BN, MS, DE, ES)\n'
                        '✓ Starter Word-by-Word (Surahs 1, 103–114) & 5 Tafsir editions\n'
                        '✓ Complete 40-Hadith editions + Book 1 previews of major collections',
                        style: TextStyle(fontSize: 12, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text('Full Hadith Collections (Optional Downloads)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
              ),
              ...repo.hadithCollections.map((col) {
                final st = dm.stateFor(col.id);
                return Card(
                  child: ListTile(
                    title: Text(col.nameEn, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(col.coverageLabel, style: const TextStyle(fontSize: 11.5)),
                        Text('Source: ${col.sourceUrl} • Last verified: ${col.lastVerified}', style: const TextStyle(fontSize: 10, color: BaytColors.neutralGrey)),
                        if (st.isDownloading) ...[
                          const SizedBox(height: 6),
                          LinearProgressIndicator(value: st.progress),
                        ],
                        if (st.error != null) Text(st.error!, style: const TextStyle(fontSize: 11, color: BaytColors.disputed)),
                      ],
                    ),
                    trailing: col.isComplete
                        ? const StatusBadge(status: ContentStatus.verified, compact: true)
                        : st.isDownloading
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                            : FilledButton.tonal(
                                onPressed: () => dm.downloadFullHadithCollection(col),
                                child: const Text('Download', style: TextStyle(fontSize: 12)),
                              ),
                  ),
                );
              }),
              const SizedBox(height: 10),
              const Card(
                child: ListTile(
                  leading: Icon(Icons.info_outline_rounded, color: BaytColors.unavailable),
                  title: Text('Kashmiri Quran Translation Package', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                  subtitle: Text('Unavailable — awaiting a verified, licensed Kashmiri digital edition. Zero AI-translated text is substituted.'),
                  trailing: StatusBadge(status: ContentStatus.unavailable, compact: true),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
