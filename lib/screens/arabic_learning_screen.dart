import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';

class ArabicLearningScreen extends StatefulWidget {
  const ArabicLearningScreen({super.key});

  @override
  State<ArabicLearningScreen> createState() => _ArabicLearningScreenState();
}

class _ArabicLearningScreenState extends State<ArabicLearningScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Arabic Learning'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: BaytColors.lightGold,
          unselectedLabelColor: const Color(0xFFBAC8C2),
          indicatorColor: BaytColors.antiqueGold,
          tabs: const [
            Tab(text: 'Quranic Roots'),
            Tab(text: '28-Letter Script'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: repo.arabicRoots.length,
            itemBuilder: (ctx, i) {
              final r = repo.arabicRoots[i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            r.root,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              context.read<AppState>().logQuickReading('arabic', r.root, seconds: 30);
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Logged root ${r.root} as studied.')));
                            },
                            icon: const Icon(Icons.check_rounded, size: 16),
                            label: const Text('Studied', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      Text('${r.translit}  •  ${r.coreMeaning}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: r.examples
                            .map((ex) => Chip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(ex, style: const TextStyle(fontFamily: 'Amiri', fontSize: 14)),
                                ))
                            .toList(),
                      ),
                      const SizedBox(height: 4),
                      Text('Quran refs: ${r.quranRef}', style: const TextStyle(fontSize: 11, color: BaytColors.neutralGrey)),
                    ],
                  ),
                ),
              );
            },
          ),
          GridView.builder(
            padding: const EdgeInsets.all(14),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: repo.arabicAlphabet.length,
            itemBuilder: (ctx, i) {
              final l = repo.arabicAlphabet[i];
              return Card(
                margin: EdgeInsets.zero,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(l.letter, style: TextStyle(fontFamily: 'Amiri', fontSize: 30, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald)),
                    Text(l.name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    Text(l.translit, style: const TextStyle(fontSize: 10, color: BaytColors.neutralGrey)),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
