import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/hadith_models.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';

class HadithDetailScreen extends StatefulWidget {
  final HadithCollectionData collection;
  const HadithDetailScreen({super.key, required this.collection});

  @override
  State<HadithDetailScreen> createState() => _HadithDetailScreenState();
}

class _HadithDetailScreenState extends State<HadithDetailScreen> {
  String _search = '';
  String _gradeFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final col = widget.collection;
    final state = context.watch<AppState>();
    final items = col.hadiths.where((h) {
      if (_gradeFilter != 'All') {
        final matchG = h.grades.any((g) => g.grade.toLowerCase().contains(_gradeFilter.toLowerCase()));
        if (!matchG) return false;
      }
      if (_search.trim().isEmpty) return true;
      final q = _search.trim().toLowerCase();
      return h.textEn.toLowerCase().contains(q) ||
          h.textAr.contains(_search.trim()) ||
          '${h.hadithNumber}' == q;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(col.nameEn, style: const TextStyle(fontSize: 16)),
            Text('${col.hadiths.length} narrations loaded • ${col.isComplete ? "Complete" : "Book 1 Preview"}', style: const TextStyle(fontSize: 11, color: BaytColors.lightGold)),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: const InputDecoration(
                    hintText: 'Search text, narrator, Arabic, or Hadith #...',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', 'Sahih', 'Hasan', 'Daif'].map((g) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(g, style: const TextStyle(fontSize: 12)),
                          selected: _gradeFilter == g,
                          onSelected: (_) => setState(() => _gradeFilter = g),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('No Hadith matched your filter.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: items.length,
                    itemBuilder: (ctx, i) {
                      final h = items[i];
                      final saved = state.isBookmarked('hadith', h.refKey);
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${col.nameEn} • Book ${h.book} • #${h.hadithNumber}',
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: BaytColors.antiqueGold),
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 20, color: saved ? BaytColors.antiqueGold : null),
                                        onPressed: () {
                                          state.toggleBookmark(
                                            itemType: 'hadith',
                                            itemRef: h.refKey,
                                            title: '${col.nameEn} #${h.hadithNumber}',
                                            snippet: h.textEn.length > 140 ? '${h.textEn.substring(0, 140)}...' : h.textEn,
                                          );
                                          state.logQuickReading('hadith', h.refKey, seconds: 25);
                                        },
                                      ),
                                      PopupMenuButton<String>(
                                        iconSize: 19,
                                        onSelected: (act) {
                                          final gradesText = h.grades.map((g) => '${g.scholar}: ${g.grade}').join('; ');
                                          final txt = '${col.nameEn} #${h.hadithNumber} (Book ${h.book})\n${h.textAr}\n\n${h.textEn}'
                                              '${gradesText.isNotEmpty ? '\nGradings: $gradesText' : ''}'
                                              '\nSource: ${col.sourceUrl}';
                                          if (act == 'copy') {
                                            Clipboard.setData(ClipboardData(text: txt));
                                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied Hadith with full reference.')));
                                          } else if (act == 'share') {
                                            Share.share(txt);
                                          } else if (act == 'report') {
                                            showCorrectionReportDialog(
                                              context,
                                              contentType: 'Hadith',
                                              reference: '${col.id} #${h.hadithNumber}',
                                              onSubmit: (issue, src) => state.submitCorrection(
                                                contentType: 'Hadith',
                                                reference: '${col.id} #${h.hadithNumber}',
                                                issueDescription: issue,
                                                suggestedSource: src,
                                              ),
                                            );
                                          }
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(value: 'copy', child: Text('Copy with Reference')),
                                          PopupMenuItem(value: 'share', child: Text('Share')),
                                          PopupMenuItem(value: 'report', child: Text('Report Correction')),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              if (h.textAr.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                SelectableText(
                                  h.textAr,
                                  textDirection: TextDirection.rtl,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontFamily: 'Amiri', fontSize: 21, height: 1.85),
                                ),
                              ],
                              const Divider(height: 18),
                              SelectableText(
                                h.textEn,
                                style: const TextStyle(fontSize: 14.5, height: 1.6),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  const StatusBadge(status: ContentStatus.verified, compact: true),
                                  ...h.grades.map((g) => Chip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text('${g.scholar}: ${g.grade}', style: const TextStyle(fontSize: 10.5)),
                                      )),
                                  if (h.grades.isEmpty)
                                    const Text(
                                      'No per-scholar grade attached in mirror (never auto-assigned).',
                                      style: TextStyle(fontSize: 10, color: BaytColors.neutralGrey, fontStyle: FontStyle.italic),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
