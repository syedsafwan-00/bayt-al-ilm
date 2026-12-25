import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';
import 'personalities_screen.dart';

class BookLibraryScreen extends StatefulWidget {
  const BookLibraryScreen({super.key});

  @override
  State<BookLibraryScreen> createState() => _BookLibraryScreenState();
}

class _BookLibraryScreenState extends State<BookLibraryScreen> {
  String _query = '';
  String _subject = 'All';

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    final subjects = ['All', ...repo.booksCatalog.map((b) => b.subject).toSet()];
    final books = repo.booksCatalog.where((b) {
      if (_subject != 'All' && b.subject != _subject) return false;
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return b.title.toLowerCase().contains(q) || b.author.toLowerCase().contains(q) || b.subject.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Advanced Islamic Book Library')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Search title, author, or discipline...',
                    prefixIcon: Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: subjects.map((s) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(s, style: const TextStyle(fontSize: 11.5)),
                          selected: _subject == s,
                          onSelected: (_) => setState(() => _subject = s),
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
              itemCount: books.length,
              itemBuilder: (_, i) {
                final b = books[i];
                final authorProfile = b.authorId.isNotEmpty
                    ? repo.personalities.where((p) => p.id == b.authorId).firstOrNull
                    : null;
                return Card(
                  child: ExpansionTile(
                    title: Text(b.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: Text('${b.author} • ${b.subject} • ${b.language}', style: const TextStyle(fontSize: 11.5)),
                    childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    children: [
                      Text(b.background, style: const TextStyle(fontSize: 13, height: 1.45)),
                      const SizedBox(height: 6),
                      Align(alignment: Alignment.centerLeft, child: Text('Editions: ${b.editions}', style: const TextStyle(fontSize: 12))),
                      const SizedBox(height: 4),
                      Align(alignment: Alignment.centerLeft, child: Text('Licence: ${b.license}', style: const TextStyle(fontSize: 11, color: BaytColors.neutralGrey))),
                      const SizedBox(height: 6),
                      Align(alignment: Alignment.centerLeft, child: const Text('Chapters / Index:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
                      Align(alignment: Alignment.centerLeft, child: Text(b.chapters.map((c) => '• $c').join('\n'), style: const TextStyle(fontSize: 12))),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          if (authorProfile != null)
                            TextButton.icon(
                              icon: const Icon(Icons.person_outline_rounded, size: 16),
                              label: const Text('Author Bio', style: TextStyle(fontSize: 12)),
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PersonalityDetailScreen(profile: authorProfile))),
                            ),
                          if (b.sourceUrl.isNotEmpty)
                            TextButton.icon(
                              icon: const Icon(Icons.open_in_new_rounded, size: 16),
                              label: const Text('Open Source Archive', style: TextStyle(fontSize: 12)),
                              onPressed: () => launchUrl(Uri.parse(b.sourceUrl), mode: LaunchMode.externalApplication),
                            ),
                        ],
                      ),
                    ],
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
