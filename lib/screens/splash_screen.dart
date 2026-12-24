import 'package:material_ui/material_ui.dart';
import '../theme/bayt_theme.dart';

class SplashScreen extends StatelessWidget {
  final String statusText;
  const SplashScreen({super.key, this.statusText = 'Loading verified library...'});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BaytColors.darkForest,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/splash_bg.jpg', fit: BoxFit.cover),
          Container(
            color: BaytColors.darkForest.withValues(alpha: 0.35),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 118,
                      height: 118,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'بيت العلم',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 38,
                      fontWeight: FontWeight.bold,
                      color: BaytColors.lightGold,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'BAYT AL-ILM',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4.0,
                      color: BaytColors.warmIvory,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'A World of Knowledge',
                    style: TextStyle(
                      fontSize: 13,
                      letterSpacing: 1.2,
                      color: Color(0xFFD0CBB9),
                    ),
                  ),
                  const SizedBox(height: 44),
                  const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation(BaytColors.antiqueGold),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    statusText,
                    style: const TextStyle(fontSize: 12, color: Color(0xFFB8C9C2)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
