import 'package:material_ui/material_ui.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_icon.dart';
import 'admin_screen.dart';
import 'arabic_learning_screen.dart';
import 'audio_centre_screen.dart';
import 'bayt_ai_screen.dart';
import 'book_library_screen.dart';
import 'comparative_screen.dart';
import 'downloads_screen.dart';
import 'events_screen.dart';
import 'history_explorer_screen.dart';
import 'knowledge_graph_screen.dart';
import 'learning_screen.dart';
import 'personalities_screen.dart';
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
      (Icons.people_alt_rounded, 'Islamic Personalities Encyclopedia', '${repo.personalities.length} verified profiles • Prophets, Ashara Mubashara, Caliphs, Scientists', const PersonalitiesScreen()),
      (Icons.hub_rounded, 'Interactive Knowledge Graph', 'Visual sourced links between people, eras, battles, books & Quran', const KnowledgeGraphScreen()),
      (Icons.event_note_rounded, 'Historical Events Database', '${repo.historicalEvents.length} landmark events with differing accounts separated', const EventsScreen()),
      (Icons.menu_book_outlined, 'Advanced Book Library', '${repo.booksCatalog.length} books across 12 Islamic disciplines & OpenITI archives', const BookLibraryScreen()),
      (Icons.history_edu_rounded, 'Islamic History Explorer', '${repo.historyPeriods.length} eras from Prophets & Seerah to Kashmir & Modern Era', Scaffold(appBar: AppBar(title: const Text('Islamic History Explorer')), body: const HistoryExplorerScreen())),
      (Icons.travel_explore_rounded, 'Explore a Topic — Research Engine', '${repo.researchTopics.length} curated dossiers + grounded multilingual search', const TopicResearchScreen()),
      (Icons.auto_awesome_rounded, 'BAYT AI — Deep Research Engine', 'Live multi-source RAG across archives, academics & scripture', const BaytAiScreen()),
      (Icons.school_rounded, 'Classical Scholars Catalogue', '${repo.scholars.length} classical imams • Works, teachers, students', const ScholarsScreen()),
      (Icons.balance_rounded, 'Comparative Scholarship (Madhahib)', 'Hanafi, Maliki, Shafi\'i, Hanbali comparative overview', const SchoolsScreen()),
      (Icons.public_rounded, 'Comparative World Scriptures', '${repo.comparativeTraditions.length} world traditions • Academic references', const ComparativeScreen()),
      (Icons.translate_rounded, 'Arabic Learning', '28-letter script guide & ${repo.arabicRoots.length} Quranic roots', const ArabicLearningScreen()),
      (Icons.headphones_rounded, 'Audio & Listening Centre', 'Attributed Quran recitations, speed, sleep timer', const AudioCentreScreen()),
      (Icons.explore_rounded, 'Calendar, Prayer & Qibla', 'Hijri converter, 6 solar methods, Qibla bearing', const ToolsScreen()),
      (Icons.insights_rounded, 'My Learning & Bookmarks', 'Saved research, reading history, notes & Hifz', Scaffold(appBar: AppBar(title: const Text('My Learning & Bookmarks')), body: const LearningScreen())),
      (Icons.cloud_download_outlined, 'Offline Download Manager', 'Download full Hadith collections & verify sizes', const DownloadsScreen()),
      (Icons.admin_panel_settings_outlined, 'Administrator Dashboard', 'Add content, SHA-256 manifest, audit log & reports', const AdminScreen()),
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      itemBuilder: (ctx, i) {
        final it = items[i];
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: (isDark ? BaytColors.antiqueGold : BaytColors.deepEmerald).withValues(alpha: 0.13),
              ),
              child: BaytIcon(it.$1, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald, size: 22),
            ),
            title: Text(it.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            subtitle: Text(it.$3, style: const TextStyle(fontSize: 11.5)),
            trailing: const BaytIcon(Icons.chevron_right_rounded, size: 20),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => it.$4)),
          ),
        );
      },
    );
  }
}
