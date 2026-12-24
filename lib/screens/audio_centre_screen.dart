import 'package:material_ui/material_ui.dart';
import '../services/audio_service.dart';
import '../services/content_repository.dart';
import '../theme/bayt_theme.dart';

class AudioCentreScreen extends StatefulWidget {
  const AudioCentreScreen({super.key});

  @override
  State<AudioCentreScreen> createState() => _AudioCentreScreenState();
}

class _AudioCentreScreenState extends State<AudioCentreScreen> {
  int _selectedSurah = 1;
  int _selectedAyah = 1;

  @override
  Widget build(BuildContext context) {
    final repo = ContentRepository.instance;
    final surah = repo.surahByNumber(_selectedSurah);

    return Scaffold(
      appBar: AppBar(title: const Text('Audio & Listening Centre')),
      body: ListenableBuilder(
        listenable: BaytAudioService.instance,
        builder: (_, _) {
          final audio = BaytAudioService.instance;
          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Card(
                color: BaytColors.deepEmerald,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      const Icon(Icons.headphones_rounded, size: 42, color: BaytColors.lightGold),
                      const SizedBox(height: 8),
                      Text(audio.selectedReciter.name, style: const TextStyle(color: BaytColors.warmIvory, fontSize: 17, fontWeight: FontWeight.w700)),
                      Text(audio.selectedReciter.sourceAttribution, style: const TextStyle(color: Color(0xFFBAC8C2), fontSize: 11)),
                      const SizedBox(height: 12),
                      Text(
                        'Selected: ${surah.englishName} (${surah.number}:$_selectedAyah)',
                        style: const TextStyle(color: BaytColors.lightGold, fontWeight: FontWeight.w600),
                      ),
                      if (audio.errorMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(audio.errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFD1B3), fontSize: 11.5)),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            color: audio.repeatAyah ? BaytColors.lightGold : const Color(0xFFBAC8C2),
                            icon: const Icon(Icons.repeat_one_rounded),
                            tooltip: 'Repeat Ayah',
                            onPressed: audio.toggleRepeat,
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: BaytColors.antiqueGold, foregroundColor: BaytColors.darkForest),
                            icon: Icon(audio.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                            label: Text(audio.isPlaying ? 'Pause' : 'Play Ayah'),
                            onPressed: () {
                              if (audio.isPlaying) {
                                audio.togglePlayPause();
                              } else {
                                audio.playAyah(_selectedSurah, _selectedAyah);
                              }
                            },
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            color: BaytColors.warmIvory,
                            icon: const Icon(Icons.stop_rounded),
                            onPressed: audio.stop,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        children: [0.75, 1.0, 1.25, 1.5].map((r) {
                          return ChoiceChip(
                            label: Text('${r}x', style: const TextStyle(fontSize: 11)),
                            selected: audio.playbackRate == r,
                            onSelected: (_) => audio.setSpeed(r),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Select Surah & Ayah', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        initialValue: _selectedSurah,
                        isExpanded: true,
                        items: repo.surahs
                            .map((s) => DropdownMenuItem(value: s.number, child: Text('${s.number}. ${s.englishName} (${s.ayahCount} ayahs)')))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() {
                              _selectedSurah = v;
                              _selectedAyah = 1;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        initialValue: _selectedAyah.clamp(1, surah.ayahCount),
                        items: List.generate(surah.ayahCount, (i) => i + 1)
                            .map((a) => DropdownMenuItem(value: a, child: Text('Ayah $a')))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedAyah = v);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Text('Attributed Reciters', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              ...BaytAudioService.reciters.map((rec) {
                final selected = audio.selectedReciter.id == rec.id;
                return Card(
                  child: ListTile(
                    leading: Icon(
                      selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: selected ? BaytColors.antiqueGold : BaytColors.neutralGrey,
                    ),
                    onTap: () => audio.selectReciter(rec),
                    title: Text(rec.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${rec.style}\n${rec.sourceAttribution}', style: const TextStyle(fontSize: 11.5)),
                  ),
                );
              }),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Sleep Timer', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [null, 5, 15, 30].map((m) {
                          return ChoiceChip(
                            label: Text(m == null ? 'Off' : '$m min'),
                            selected: audio.sleepMinutesRemaining == m,
                            onSelected: (_) => audio.setSleepTimer(m),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
