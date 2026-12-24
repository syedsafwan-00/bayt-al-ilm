import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../l10n/app_languages.dart';
import '../providers/app_state.dart';
import '../theme/bayt_theme.dart';
import 'hadith_hub_screen.dart';
import 'home_screen.dart';
import 'learning_screen.dart';
import 'library_hub_screen.dart';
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

  void _navigateTo(int tab) => setState(() => _index = tab);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final lang = state.uiLang;
    final wide = MediaQuery.sizeOf(context).width >= 760;

    final screens = [
      HomeScreen(onNavigateTab: _navigateTo),
      const QuranHubScreen(),
      const HadithHubScreen(),
      const LibraryHubScreen(),
      const LearningScreen(),
    ];

    final titles = [
      'BAYT AL-ILM',
      AppLanguages.tr(lang, 'quran'),
      AppLanguages.tr(lang, 'hadith'),
      AppLanguages.tr(lang, 'library'),
      AppLanguages.tr(lang, 'learning'),
    ];

    final destinations = [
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
      NavigationDestination(
        icon: const Icon(Icons.account_balance_outlined),
        selectedIcon: const Icon(Icons.account_balance_rounded),
        label: AppLanguages.tr(lang, 'library'),
      ),
      NavigationDestination(
        icon: const Icon(Icons.insights_outlined),
        selectedIcon: const Icon(Icons.insights_rounded),
        label: AppLanguages.tr(lang, 'learning'),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.asset('assets/images/logo.png', width: 28, height: 28),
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
              const Text(
                'بيت العلم',
                style: TextStyle(fontFamily: 'Amiri', fontSize: 18, color: BaytColors.lightGold),
              ),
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
            tooltip: 'Toggle Light / Dark Theme',
            icon: Icon(state.themeMode == ThemeMode.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: state.toggleTheme,
          ),
          IconButton(
            tooltip: AppLanguages.tr(lang, 'settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: _navigateTo,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: d.icon,
                    selectedIcon: d.selectedIcon,
                    label: Text(d.label),
                  ),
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
              selectedIndex: _index,
              onDestinationSelected: _navigateTo,
              destinations: destinations,
            ),
    );
  }
}
