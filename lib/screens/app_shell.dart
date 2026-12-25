import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../l10n/app_languages.dart';
import '../providers/app_state.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_icon.dart';
import 'bayt_ai_screen.dart';
import 'book_library_screen.dart';
import 'hadith_hub_screen.dart';
import 'history_explorer_screen.dart';
import 'home_screen.dart';
import 'knowledge_graph_screen.dart';
import 'learning_screen.dart';
import 'library_hub_screen.dart';
import 'personalities_screen.dart';
import 'quran_hub_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _navigateTo(int tab) => setState(() => _index = tab.clamp(0, 5));

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final lang = state.uiLang;
    final wide = MediaQuery.sizeOf(context).width >= 780;

    final screens = [
      HomeScreen(onNavigateTab: _navigateTo),
      const QuranHubScreen(),
      const HadithHubScreen(),
      const HistoryExplorerScreen(),
      const LibraryHubScreen(),
      const LearningScreen(),
    ];

    final titles = [
      'BAYT AL-ILM',
      AppLanguages.tr(lang, 'quran'),
      AppLanguages.tr(lang, 'hadith'),
      'Islamic History',
      AppLanguages.tr(lang, 'library'),
      AppLanguages.tr(lang, 'learning'),
    ];

    final bottomDests = [
      NavigationDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: const Icon(Icons.home_rounded),
        label: AppLanguages.tr(lang, 'home'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.menu_book_outlined),
        selectedIcon: const Icon(Icons.menu_book_rounded),
        label: AppLanguages.tr(lang, 'quran'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.library_books_outlined),
        selectedIcon: const Icon(Icons.library_books_rounded),
        label: AppLanguages.tr(lang, 'hadith'),
      ),
      const NavigationDestination(
        icon: Icon(Icons.history_edu_outlined),
        selectedIcon: Icon(Icons.history_edu_rounded),
        label: 'History',
      ),
      NavigationDestination(
        icon: const Icon(Icons.account_balance_outlined),
        selectedIcon: const Icon(Icons.account_balance_rounded),
        label: AppLanguages.tr(lang, 'library'),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: const BaytImageAsset('assets/images/logo.png', width: 28, height: 28),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                titles[_index],
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: BaytTheme.fontForLang(lang),
                  letterSpacing: _index == 0 ? 1.5 : 0.2,
                ),
              ),
            ),
            if (_index == 0) ...[
              const SizedBox(width: 8),
              const Text('بيت العلم', style: TextStyle(fontFamily: 'Amiri', fontSize: 18, color: BaytColors.lightGold)),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Universal Search',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen())),
          ),
          IconButton(
            tooltip: 'BAYT AI Research',
            icon: const Icon(Icons.auto_awesome_rounded, color: BaytColors.lightGold),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BaytAiScreen())),
          ),
          IconButton(
            tooltip: 'Toggle Light / Dark Theme',
            icon: Icon(state.themeMode == ThemeMode.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: state.toggleTheme,
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(color: BaytColors.deepEmerald),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: const BaytImageAsset('assets/images/logo.png', width: 48, height: 48),
                  ),
                  const SizedBox(height: 10),
                  const Text('BAYT AL-ILM • بيت العلم', style: TextStyle(color: BaytColors.lightGold, fontWeight: FontWeight.w700, fontSize: 16)),
                  const Text('A World of Knowledge', style: TextStyle(color: Color(0xFFCAD5CE), fontSize: 12)),
                ],
              ),
            ),
            _drawerTile(context, Icons.home_rounded, '1. Home', () { Navigator.pop(context); _navigateTo(0); }),
            _drawerTile(context, Icons.menu_book_rounded, '2. Qur\'an', () { Navigator.pop(context); _navigateTo(1); }),
            _drawerTile(context, Icons.library_books_rounded, '3. Hadith', () { Navigator.pop(context); _navigateTo(2); }),
            _drawerTile(context, Icons.history_edu_rounded, '4. History & Timeline', () { Navigator.pop(context); _navigateTo(3); }),
            _drawerTile(context, Icons.people_alt_rounded, '5. Personalities', () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const PersonalitiesScreen())); }),
            _drawerTile(context, Icons.account_balance_rounded, '6. Library & Books', () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const BookLibraryScreen())); }),
            _drawerTile(context, Icons.auto_awesome_rounded, '7. AI Research (Bayt AI)', () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const BaytAiScreen())); }),
            _drawerTile(context, Icons.hub_outlined, 'Knowledge Graph', () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const KnowledgeGraphScreen())); }),
            _drawerTile(context, Icons.bookmarks_rounded, '8. Bookmarks & Learning', () { Navigator.pop(context); _navigateTo(5); }),
            const Divider(),
            _drawerTile(context, Icons.settings_rounded, '9. Settings & Languages', () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())); }),
          ],
        ),
      ),
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              selectedIndex: _index.clamp(0, 4),
              onDestinationSelected: _navigateTo,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final d in bottomDests)
                  NavigationRailDestination(icon: d.icon, selectedIcon: d.selectedIcon, label: Text(d.label)),
              ],
            ),
          Expanded(
            child: IndexedStack(index: _index, children: screens),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _index.clamp(0, 4),
              onDestinationSelected: _navigateTo,
              destinations: bottomDests,
            ),
    );
  }

  Widget _drawerTile(BuildContext context, IconData icon, String title, VoidCallback onTap) {
    return ListTile(leading: BaytIcon(icon, color: BaytColors.antiqueGold, size: 22), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)), onTap: onTap);
  }
}
