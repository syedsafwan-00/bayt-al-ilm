import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class ReciterInfo {
  final String id;
  final String name;
  final String style;
  final String everyAyahFolder;
  final String sourceAttribution;

  const ReciterInfo({
    required this.id,
    required this.name,
    required this.style,
    required this.everyAyahFolder,
    required this.sourceAttribution,
  });
}

class BaytAudioService extends ChangeNotifier {
  BaytAudioService._() {
    _player.onPlayerStateChanged.listen((s) {
      isPlaying = s == PlayerState.playing;
      notifyListeners();
    });
    _player.onPositionChanged.listen((p) {
      position = p;
      notifyListeners();
    });
    _player.onDurationChanged.listen((d) {
      duration = d;
      notifyListeners();
    });
    _player.onPlayerComplete.listen((_) {
      if (repeatAyah && currentSurah != null && currentAyah != null) {
        playAyah(currentSurah!, currentAyah!);
      } else {
        isPlaying = false;
        notifyListeners();
      }
    });
  }

  static final BaytAudioService instance = BaytAudioService._();

  static const List<ReciterInfo> reciters = [
    ReciterInfo(
      id: 'alafasy',
      name: 'Mishary Rashid Alafasy',
      style: 'Murattal (128 kbps)',
      everyAyahFolder: 'Alafasy_128kbps',
      sourceAttribution: 'EveryAyah.com / Islamic Audio Archive',
    ),
    ReciterInfo(
      id: 'abdulbasit',
      name: 'Abdul Basit Abdus Samad',
      style: 'Murattal (64 kbps)',
      everyAyahFolder: 'Abdul_Basit_Murattal_64kbps',
      sourceAttribution: 'EveryAyah.com / Islamic Audio Archive',
    ),
    ReciterInfo(
      id: 'husary',
      name: 'Mahmoud Khalil Al-Husary',
      style: 'Murattal (64 kbps — Classic Study)',
      everyAyahFolder: 'Husary_64kbps',
      sourceAttribution: 'EveryAyah.com / Islamic Audio Archive',
    ),
    ReciterInfo(
      id: 'sudais',
      name: 'Abdur-Rahman as-Sudais',
      style: 'Murattal (64 kbps)',
      everyAyahFolder: 'Abdurrahmaan_As-Sudais_64kbps',
      sourceAttribution: 'EveryAyah.com / Islamic Audio Archive',
    ),
  ];

  final AudioPlayer _player = AudioPlayer();
  ReciterInfo selectedReciter = reciters.first;
  int? currentSurah;
  int? currentAyah;
  bool isPlaying = false;
  bool repeatAyah = false;
  double playbackRate = 1.0;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  String? errorMessage;
  Timer? _sleepTimer;
  int? sleepMinutesRemaining;

  String ayahUrl(int surah, int ayah) {
    final s = surah.toString().padLeft(3, '0');
    final a = ayah.toString().padLeft(3, '0');
    return 'https://everyayah.com/data/${selectedReciter.everyAyahFolder}/$s$a.mp3';
  }

  void selectReciter(ReciterInfo reciter) {
    selectedReciter = reciter;
    notifyListeners();
  }

  void toggleRepeat() {
    repeatAyah = !repeatAyah;
    notifyListeners();
  }

  Future<void> setSpeed(double rate) async {
    playbackRate = rate;
    await _player.setPlaybackRate(rate);
    notifyListeners();
  }

  void setSleepTimer(int? minutes) {
    _sleepTimer?.cancel();
    sleepMinutesRemaining = minutes;
    if (minutes != null && minutes > 0) {
      _sleepTimer = Timer(Duration(minutes: minutes), () {
        stop();
        sleepMinutesRemaining = null;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  Future<void> playAyah(int surah, int ayah) async {
    currentSurah = surah;
    currentAyah = ayah;
    errorMessage = null;
    notifyListeners();
    try {
      await _player.stop();
      await _player.setPlaybackRate(playbackRate);
      await _player.play(UrlSource(ayahUrl(surah, ayah)));
    } catch (e) {
      errorMessage = 'Audio stream unavailable offline or network error. Reciter: ${selectedReciter.name}.';
      notifyListeners();
    }
  }

  Future<void> togglePlayPause() async {
    if (isPlaying) {
      await _player.pause();
    } else if (currentSurah != null && currentAyah != null) {
      await _player.resume();
    }
  }

  Future<void> stop() async {
    await _player.stop();
    isPlaying = false;
    notifyListeners();
  }
}
