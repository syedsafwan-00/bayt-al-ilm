import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../theme/bayt_theme.dart';
import '../widgets/bayt_patterns.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _ctrl = PageController();
  int _page = 0;

  static const _slides = [
    (
      icon: Icons.verified_rounded,
      arTitle: 'الأمانة العلمية والتوثيق',
      title: 'Non-Negotiable Authenticity',
      body:
          'Every Quran verse, translation, Hadith, and scholarly entry carries traceable source attribution, license details, and transparent verification status. Zero fabricated texts or unverified rulings.',
    ),
    (
      icon: Icons.translate_rounded,
      arTitle: 'منصة متعددة اللغات',
      title: '13 Languages, Independent Controls',
      body:
          'Read Arabic original side-by-side with up to two translations simultaneously. Choose independent languages for UI, Quran, Hadith, Tafsir, and research — with full offline RTL/LTR typography.',
    ),
    (
      icon: Icons.menu_book_rounded,
      arTitle: 'مكتبة رقمية ورحلة في العلم',
      title: 'Offline Library & Personal Study',
      body:
          'Complete verbatim Tanzil Uthmani Quran (114 Surahs, 6,236 Ayahs), 12 full translations, 10 authentic Hadith collections, classical scholars, comparative scriptures, tools, and private learning tracking.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: IslamicPatternBackground(
        opacity: 0.055,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset('assets/images/logo.png', width: 32, height: 32),
                        ),
                        const SizedBox(width: 10),
                        const Text('BAYT AL-ILM', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.5)),
                      ],
                    ),
                    TextButton(
                      onPressed: () => context.read<AppState>().completeOnboarding(),
                      child: const Text('Skip'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _ctrl,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemCount: _slides.length,
                  itemBuilder: (ctx, i) {
                    final s = _slides[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 30),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 108,
                            height: 108,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: (isDark ? BaytColors.antiqueGold : BaytColors.deepEmerald).withValues(alpha: 0.12),
                              border: Border.all(
                                color: BaytColors.antiqueGold.withValues(alpha: 0.6),
                                width: 1.5,
                              ),
                            ),
                            child: Icon(s.icon, size: 48, color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            s.arTitle,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: isDark ? BaytColors.lightGold : BaytColors.deepEmerald,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            s.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            s.body,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.65,
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.78),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_slides.length, (i) {
                        final active = i == _page;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          height: 7,
                          width: active ? 24 : 7,
                          decoration: BoxDecoration(
                            color: active ? BaytColors.antiqueGold : BaytColors.neutralGrey.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: isDark ? BaytColors.antiqueGold : BaytColors.deepEmerald,
                          foregroundColor: isDark ? BaytColors.darkForest : BaytColors.warmIvory,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () {
                          if (_page < _slides.length - 1) {
                            _ctrl.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
                          } else {
                            context.read<AppState>().completeOnboarding();
                          }
                        },
                        child: Text(
                          _page < _slides.length - 1 ? 'Continue' : 'Enter Bayt al-Ilm',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
