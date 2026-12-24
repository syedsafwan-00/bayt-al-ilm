import 'package:material_ui/material_ui.dart';
import '../models/provenance.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';

class SchoolsScreen extends StatelessWidget {
  const SchoolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    final disclaimer = repo.schoolsRaw['disclaimer'] as String? ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Schools & Scholarly Differences')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: BaytColors.pending.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      StatusBadge(status: ContentStatus.pending, compact: true),
                      SizedBox(width: 8),
                      Text('Non-Fatwa Educational Summary', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(disclaimer, style: const TextStyle(fontSize: 12, height: 1.45)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ...repo.fiqhTopics.map((topic) => Card(
                child: ExpansionTile(
                  title: Text(topic.titleEn, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: Text(topic.titleAr, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 16, color: BaytColors.antiqueGold)),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: BaytColors.verified.withValues(alpha: 0.08),
                      ),
                      child: Text('Area of Agreement: ${topic.agreement}', style: const TextStyle(fontSize: 12.5, height: 1.45)),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Primary Refs: ${topic.primaryRefs.join(' • ')}', style: const TextStyle(fontSize: 11, color: BaytColors.neutralGrey, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(height: 10),
                    ...topic.positions.map((pos) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: BaytColors.antiqueGold.withValues(alpha: 0.3)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pos.school, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: BaytColors.antiqueGold)),
                              const SizedBox(height: 3),
                              Text(pos.summary, style: const TextStyle(fontSize: 12.5, height: 1.4)),
                              const SizedBox(height: 3),
                              Text('Evidence: ${pos.evidence}', style: const TextStyle(fontSize: 11, color: BaytColors.neutralGrey, fontStyle: FontStyle.italic)),
                            ],
                          ),
                        )),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}
