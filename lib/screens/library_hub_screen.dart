import 'package:material_ui/material_ui.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import 'admin_screen.dart';
import 'arabic_learning_screen.dart';
import 'audio_centre_screen.dart';
import 'bayt_ai_screen.dart';
import 'comparative_screen.dart';
import 'downloads_screen.dart';
import 'scholars_screen.dart';
import 'schools_screen.dart';
import 'tools_screen.dart';
import 'topic_research_screen.dart';

class LibraryHubScreen extends StatelessWidget {
  const LibraryHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    final items = [
      (Icons.travel_explore_rounded, 'Explore a Topic — Research Engine', '${repo.researchTopics.length} curated dossiers + grounded multilingual search', const TopicResearchScreen()),
      (Icons.history_edu_rounded, 'Classical Scholars', '${repo.scholars.length} verified profiles • Works, teachers, students', const ScholarsScreen()),
      (Icons.balance_rounded, 'Schools & Scholarly Differences', 'Hanafi, Maliki, Shafi\'i, Hanbali comparative overview', const SchoolsScreen()),
      (Icons.public_rounded, 'Comparative Scriptures', '${repo.comparativeTraditions.length} world traditions • Academic references', const ComparativeScreen()),
      (Icons.translate_rounded, 'Arabic Learning', '28-letter script guide & ${repo.arabicRoots.length} Quranic roots', const ArabicLearningScreen()),
      (Icons.auto_awesome_rounded, 'Bayt AI Research Assistant', 'Retrieval-only RAG • Zero fabricated citations', const BaytAiScreen()),
      (Icons.headphones_rounded, 'Audio & Listening Centre', 'Attributed Quran recitations, speed, sleep timer', const AudioCentreScreen()),
      (Icons.explore_rounded, 'Calendar, Prayer & Qibla', 'Hijri converter, 6 solar methods, Qibla bearing', const ToolsScreen()),
      (Icons.cloud_download_outlined, 'Offline Download Manager', 'Download full Hadith collections & verify sizes', const DownloadsScreen()),
      (Icons.admin_panel_settings_outlined, 'Verification & Editorial Admin', 'SHA-256 manifest, audit log & correction inbox', const AdminScreen()),
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      itemBuilder: (ctx, i) {
        final it = items[i];
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: (isDark ? BaytColors.antiqueGold : BaytColors.deepEmerald).withValues(alpha: 0.13),
              ),
              child: Icon(it.$1, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald),
            ),
            title: Text(it.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
            subtitle: Text(it.$3, style: const TextStyle(fontSize: 12)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => it.$4)),
          ),
        );
      },
    );
  }
}
