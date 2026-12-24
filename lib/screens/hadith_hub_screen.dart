import 'package:material_ui/material_ui.dart';
import '../models/provenance.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';
import 'downloads_screen.dart';
import 'hadith_detail_screen.dart';

class HadithHubScreen extends StatefulWidget {
  const HadithHubScreen({super.key});

  @override
  State<HadithHubScreen> createState() => _HadithHubScreenState();
}

class _HadithHubScreenState extends State<HadithHubScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final collections = ContentRepository.instance.hadithCollections.where((c) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return c.nameEn.toLowerCase().contains(q) ||
          c.nameAr.contains(_query.trim()) ||
          c.compiler.toLowerCase().contains(q);
    }).toList();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          color: isDark ? BaytColors.forestSurface : BaytColors.parchment,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, size: 19, color: BaytColors.antiqueGold),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Coverage & Grading Policy: We never invent grades or claim a preview is complete. '
                    'Multi-scholar gradings (e.g. Al-Albani, Shuaib Al Arnaut, Zubair Ali Zai) are preserved.',
                    style: TextStyle(fontSize: 11.5, height: 1.4),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen())),
                  child: const Text('Full Packs', style: TextStyle(fontSize: 11.5)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: const InputDecoration(
            hintText: 'Filter Hadith collections or compiler...',
            prefixIcon: Icon(Icons.search_rounded),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        ...collections.map((col) => Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => HadithDetailScreen(collection: col)),
                ),
                leading: CircleAvatar(
                  backgroundColor: (isDark ? BaytColors.antiqueGold : BaytColors.deepEmerald).withValues(alpha: 0.14),
                  child: Text('${col.hadiths.length}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald)),
                ),
                title: Row(
                  children: [
                    Expanded(child: Text(col.nameEn, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
                    Text(col.nameAr, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Amiri', fontSize: 18, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald)),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 3),
                    Text(col.compiler, style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        StatusBadge(status: ContentStatus.fromString(col.verificationStatus), compact: true),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: (col.isComplete ? BaytColors.verified : BaytColors.pending).withValues(alpha: 0.12),
                          ),
                          child: Text(
                            col.isComplete ? 'Complete (${col.hadiths.length})' : 'Preview (${col.hadiths.length})',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: col.isComplete ? BaytColors.verified : BaytColors.pending,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            )),
      ],
    );
  }
}
