import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final manifest = ContentRepository.instance.manifest;
    final validation = (manifest['validation'] as Map<String, dynamic>?) ?? {};
    final quran = (manifest['quran'] as Map<String, dynamic>?) ?? {};

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Verification & Editorial Admin'),
          bottom: const TabBar(
            labelColor: BaytColors.lightGold,
            unselectedLabelColor: Color(0xFFBAC8C2),
            indicatorColor: BaytColors.antiqueGold,
            tabs: [
              Tab(text: 'Provenance'),
              Tab(text: 'Reports'),
              Tab(text: 'Audit Log'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Automated Dataset Integrity', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                            StatusBadge(status: ContentStatus.verified, compact: true),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Checks Passed: ${validation['passed'] ?? 0}  •  Failed: ${validation['failed'] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('Manifest Generated: ${manifest['generatedAt'] ?? ''}', style: const TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
                        const Divider(height: 18),
                        Text('Quran Source: ${quran['title'] ?? ''}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        Text('License: ${quran['license'] ?? ''}', style: const TextStyle(fontSize: 11.5)),
                        SelectableText('SHA-256: ${quran['sha256'] ?? ''}', style: const TextStyle(fontSize: 10.5, fontFamily: 'monospace')),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Text('Translation Registry & Checksums', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                ),
                ...ContentRepository.instance.translationCatalog.map((t) => Card(
                      child: ListTile(
                        title: Text('${t.language} — ${t.translator}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: Text('${t.ayahCount}/6236 ayahs • ${t.license}\nLast verified: ${t.lastVerified}', style: const TextStyle(fontSize: 11)),
                        trailing: StatusBadge(status: ContentStatus.fromString(t.verificationStatus), compact: true),
                      ),
                    )),
              ],
            ),
            state.reports.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No correction reports submitted yet.\n\nUsers can report potential errors from any Quran verse or Hadith menu.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: BaytColors.neutralGrey),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: state.reports.length,
                    itemBuilder: (ctx, i) {
                      final r = state.reports[i];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('${r.contentType} • ${r.reference}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Chip(visualDensity: VisualDensity.compact, label: Text(r.status.toUpperCase(), style: const TextStyle(fontSize: 10))),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(r.issueDescription, style: const TextStyle(fontSize: 13)),
                              if (r.suggestedSource.isNotEmpty) Text('Source hint: ${r.suggestedSource}', style: const TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
                              const SizedBox(height: 8),
                              if (r.id != null)
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    OutlinedButton(onPressed: () => state.updateReportStatus(r.id!, 'reviewed'), child: const Text('Mark Reviewed')),
                                    FilledButton.tonal(onPressed: () => state.updateReportStatus(r.id!, 'approved'), child: const Text('Approve')),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
            ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: state.auditLog.length,
              itemBuilder: (ctx, i) {
                final a = state.auditLog[i];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.history_rounded, color: BaytColors.antiqueGold),
                    title: Text('${a.action} — ${a.targetRef}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    subtitle: Text('${a.details}\n${a.actor} • ${a.timestamp}', style: const TextStyle(fontSize: 11)),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
