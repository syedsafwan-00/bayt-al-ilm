import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/encyclopedia_models.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  Future<void> _addBookDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final authorCtrl = TextEditingController();
    final subjCtrl = TextEditingController(text: 'Islamic history');
    final urlCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Verified Book'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Book Title')),
              const SizedBox(height: 8),
              TextField(controller: authorCtrl, decoration: const InputDecoration(labelText: 'Author / Compiler')),
              const SizedBox(height: 8),
              TextField(controller: subjCtrl, decoration: const InputDecoration(labelText: 'Subject')),
              const SizedBox(height: 8),
              TextField(controller: urlCtrl, decoration: const InputDecoration(labelText: 'Source / Archive URL (optional)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              await ContentRepository.instance.addAdminBook(BookRecord(
                id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                title: titleCtrl.text.trim(),
                author: authorCtrl.text.trim().isNotEmpty ? authorCtrl.text.trim() : 'Unspecified',
                authorId: '',
                subject: subjCtrl.text.trim(),
                language: 'Arabic / English',
                background: 'Added via local Administrator Dashboard.',
                editions: 'Verify edition & license before redistribution.',
                chapters: const ['See source archive'],
                sourceUrl: urlCtrl.text.trim(),
                license: 'Administrator entry — verify license',
              ));
              if (context.mounted) await context.read<AppState>().refreshPersonalData();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _addEventDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final dateCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Historical Event'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Event Title')),
              const SizedBox(height: 8),
              TextField(controller: dateCtrl, decoration: const InputDecoration(labelText: 'Date (Hijri / CE)')),
              const SizedBox(height: 8),
              TextField(controller: locCtrl, decoration: const InputDecoration(labelText: 'Location')),
              const SizedBox(height: 8),
              TextField(controller: descCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Summary & Source')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              await ContentRepository.instance.addAdminEvent(HistoricalEventItem(
                id: 'ev_${DateTime.now().millisecondsSinceEpoch}',
                title: titleCtrl.text.trim(),
                titleAr: '',
                date: dateCtrl.text.trim(),
                location: locCtrl.text.trim(),
                background: descCtrl.text.trim(),
                keyPeople: const [],
                causes: 'Added via local Administrator Dashboard — pending peer review.',
                chronology: '',
                consequences: '',
                differentAccounts: 'Awaiting multi-source review.',
                primarySources: const [],
                scholarlyRefs: const [],
                relatedEvents: const [],
                quranRefs: const [],
                status: 'pending',
              ));
              if (context.mounted) await context.read<AppState>().refreshPersonalData();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final repo = ContentRepository.instance;
    final manifest = repo.manifest;
    final validation = (manifest['validation'] as Map<String, dynamic>?) ?? {};
    final quran = (manifest['quran'] as Map<String, dynamic>?) ?? {};

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Administrator Dashboard'),
          bottom: const TabBar(
            isScrollable: true,
            labelColor: BaytColors.lightGold,
            unselectedLabelColor: Color(0xFFBAC8C2),
            indicatorColor: BaytColors.antiqueGold,
            tabs: [
              Tab(text: 'Provenance'),
              Tab(text: 'Manage & Index'),
              Tab(text: 'Reports'),
              Tab(text: 'Audit Log'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // 1. Provenance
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
                ...repo.translationCatalog.map((t) => Card(
                      child: ListTile(
                        title: Text('${t.language} — ${t.translator}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: Text('${t.ayahCount}/6236 ayahs • ${t.license}\nLast verified: ${t.lastVerified}', style: const TextStyle(fontSize: 11)),
                        trailing: StatusBadge(status: ContentStatus.fromString(t.verificationStatus), compact: true),
                      ),
                    )),
              ],
            ),

            // 2. Content Management & Search Index Stats
            ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Live Knowledge Index Monitor', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                        const SizedBox(height: 8),
                        Text(
                          '• Quran Ayahs (Tanzil v1.1): ${repo.allAyahs.length}\n'
                          '• Mushaf Pages / Hizb: ${repo.totalMushafPages} pages / 60 Hizb\n'
                          '• Hadith Offline Records: ${repo.hadithCollections.fold<int>(0, (s, c) => s + c.hadiths.length)}\n'
                          '• Personalities Encyclopedia: ${repo.personalities.length}\n'
                          '• History Eras: ${repo.historyPeriods.length}\n'
                          '• Historical Events: ${repo.historicalEvents.length}\n'
                          '• Classical Books Catalogue: ${repo.booksCatalog.length}\n'
                          '• Research Dossiers: ${repo.researchTopics.length}\n'
                          '• Asbab al-Nuzul Entries: ${repo.asbabNuzul.length}\n'
                          '• Failed Source Retrievals (session): ${repo.failedSourceRetrievals}',
                          style: const TextStyle(fontSize: 12.5, height: 1.55),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Local Content Curation (Audited)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                        const SizedBox(height: 4),
                        const Text('New entries are tagged pending/local until verified by a qualified administrator on the server CMS.', style: TextStyle(fontSize: 11.5, color: BaytColors.neutralGrey)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              icon: const Icon(Icons.menu_book_outlined, size: 17),
                              label: const Text('Add Book'),
                              onPressed: () => _addBookDialog(context),
                            ),
                            FilledButton.tonalIcon(
                              icon: const Icon(Icons.event_note_outlined, size: 17),
                              label: const Text('Add Historical Event'),
                              onPressed: () => _addEventDialog(context),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // 3. Correction Reports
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

            // 4. Audit Log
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
