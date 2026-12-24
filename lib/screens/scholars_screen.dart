import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/library_models.dart';
import '../models/provenance.dart';
import '../providers/app_state.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';

class ScholarsScreen extends StatefulWidget {
  const ScholarsScreen({super.key});

  @override
  State<ScholarsScreen> createState() => _ScholarsScreenState();
}

class _ScholarsScreenState extends State<ScholarsScreen> {
  String _query = '';
  String _school = 'All';

  @override
  Widget build(BuildContext context) {
    final all = ContentRepository.instance.scholars;
    final filtered = all.where((s) {
      if (_school != 'All' && !s.school.toLowerCase().contains(_school.toLowerCase())) return false;
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return s.nameEn.toLowerCase().contains(q) ||
          s.nameAr.contains(_query.trim()) ||
          s.disciplines.any((d) => d.toLowerCase().contains(q)) ||
          s.works.any((w) => w.title.toLowerCase().contains(q));
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Classical Scholars Catalogue')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Search scholar, work, or discipline...',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', 'Hanafi', 'Maliki', 'Shafi', 'Hanbali', 'Muhaddith'].map((sc) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(sc, style: const TextStyle(fontSize: 12)),
                          selected: _school == sc,
                          onSelected: (_) => setState(() => _school = sc),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: filtered.length,
              itemBuilder: (ctx, i) {
                final s = filtered[i];
                return Card(
                  child: ListTile(
                    onTap: () {
                      context.read<AppState>().logQuickReading('scholar', s.id, seconds: 20);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => _ScholarDetailScreen(scholar: s)));
                    },
                    title: Row(
                      children: [
                        Expanded(child: Text(s.nameEn, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                        Text(s.nameAr, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 16, color: BaytColors.antiqueGold)),
                      ],
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 2),
                        Text('${s.birthHijri}–${s.deathHijri} (${s.birthCe}–${s.deathCe}) • ${s.region}', style: const TextStyle(fontSize: 11.5)),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            StatusBadge(status: ContentStatus.fromString(s.verificationStatus), compact: true),
                            Chip(visualDensity: VisualDensity.compact, label: Text(s.school, style: const TextStyle(fontSize: 10))),
                          ],
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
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

class _ScholarDetailScreen extends StatelessWidget {
  final Scholar scholar;
  const _ScholarDetailScreen({required this.scholar});

  @override
  Widget build(BuildContext context) {
    final s = scholar;
    return Scaffold(
      appBar: AppBar(title: Text(s.nameEn, style: const TextStyle(fontSize: 16))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s.nameAr, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'Amiri', fontSize: 28, color: BaytColors.antiqueGold)),
          const SizedBox(height: 4),
          Text('${s.birthHijri}–${s.deathHijri}  •  ${s.birthCe}–${s.deathCe}', style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('${s.region}  •  ${s.period}  •  ${s.school}', style: const TextStyle(fontSize: 12.5, color: BaytColors.neutralGrey)),
          const SizedBox(height: 10),
          StatusBadge(status: ContentStatus.fromString(s.verificationStatus)),
          const Divider(height: 24),
          const Text('Biography', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(s.bio, style: const TextStyle(fontSize: 14, height: 1.6)),
          const SizedBox(height: 16),
          const Text('Disciplines', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: s.disciplines.map((d) => Chip(label: Text(d, style: const TextStyle(fontSize: 12)))).toList()),
          const SizedBox(height: 16),
          const Text('Notable Teachers', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(s.teachers.join('  •  '), style: const TextStyle(fontSize: 13.5, height: 1.5)),
          const SizedBox(height: 14),
          const Text('Notable Students', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(s.students.join('  •  '), style: const TextStyle(fontSize: 13.5, height: 1.5)),
          const SizedBox(height: 16),
          const Text('Documented Works (Select Catalogue)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('This list is a verified starter catalogue — not an exhaustive bibliography.', style: TextStyle(fontSize: 11, color: BaytColors.neutralGrey)),
          const SizedBox(height: 8),
          ...s.works.map((w) => Card(
                child: ListTile(
                  title: Text(w.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${w.discipline} • ${w.attribution}', style: const TextStyle(fontSize: 12)),
                      Text('Archive: ${w.archive}', style: const TextStyle(fontSize: 11, color: BaytColors.neutralGrey)),
                      const SizedBox(height: 4),
                      StatusBadge(status: ContentStatus.fromString(w.status), compact: true),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}
