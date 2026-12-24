import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';

class ComparativeScreen extends StatelessWidget {
  const ComparativeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Comparative Scriptures')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: BaytColors.reviewed.withValues(alpha: 0.09),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(repo.comparativePolicy, style: const TextStyle(fontSize: 12, height: 1.45)),
            ),
          ),
          const SizedBox(height: 8),
          ...repo.comparativeTraditions.map((tr) => Card(
                child: ExpansionTile(
                  title: Row(
                    children: [
                      Expanded(child: Text(tr.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                      Text(tr.nameAr, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 17, color: BaytColors.antiqueGold)),
                    ],
                  ),
                  subtitle: Text('${tr.texts.length} documented scripture group(s)'),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  children: [
                    Text(tr.overview, style: const TextStyle(fontSize: 12.5, height: 1.5)),
                    const SizedBox(height: 10),
                    ...tr.texts.map((tx) => Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: BaytColors.borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text(tx.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
                                  StatusBadge(status: ContentStatus.fromString(tx.status), compact: true),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text('Language: ${tx.originalLanguage}', style: const TextStyle(fontSize: 11.5)),
                              Text('Period: ${tx.period}', style: const TextStyle(fontSize: 11.5)),
                              Text('Structure: ${tx.structure}', style: const TextStyle(fontSize: 11.5)),
                              Text('Attribution: ${tx.attribution}', style: const TextStyle(fontSize: 11.5)),
                              const SizedBox(height: 6),
                              Text('Academic Context: ${tx.academicContext}', style: const TextStyle(fontSize: 12, height: 1.4)),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: BaytColors.antiqueGold.withValues(alpha: 0.1),
                                ),
                                child: Text(
                                  'Islamic Theological Perspective (clearly separated): ${tx.islamicPerspectiveNote}',
                                  style: const TextStyle(fontSize: 11.5, height: 1.35),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text('Licence: ${tx.licenseStatus}', style: const TextStyle(fontSize: 10.5, color: BaytColors.neutralGrey)),
                              const SizedBox(height: 4),
                              TextButton.icon(
                                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                                label: Text(tx.archiveName, style: const TextStyle(fontSize: 12)),
                                onPressed: () {
                                  context.read<AppState>().logQuickReading('comparative', tx.title, seconds: 20);
                                  launchUrl(Uri.parse(tx.archiveUrl), mode: LaunchMode.externalApplication);
                                },
                              ),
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
