import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:provider/provider.dart';
import 'l10n/app_languages.dart';
import 'providers/app_state.dart';
import 'screens/app_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'services/content_repository.dart';
import 'services/db_service.dart';
import 'theme/bayt_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BaytAlIlmRoot());
}

class BaytAlIlmRoot extends StatefulWidget {
  const BaytAlIlmRoot({super.key});

  @override
  State<BaytAlIlmRoot> createState() => _BaytAlIlmRootState();
}

class _BaytAlIlmRootState extends State<BaytAlIlmRoot> {
  final AppState _appState = AppState();
  bool _ready = false;
  String _bootStatus = 'Initialising offline database...';
  String? _bootError;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      await DbService.instance.init();
      setState(() => _bootStatus = 'Loading verified Quran & Hadith library...');
      await ContentRepository.instance.initialize();
      setState(() => _bootStatus = 'Restoring language & study preferences...');
      await _appState.init();
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (mounted) setState(() => _bootError = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'BAYT AL-ILM',
        theme: BaytTheme.darkTheme(),
        home: _bootError == null
            ? SplashScreen(statusText: _bootStatus)
            : Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Startup error: $_bootError'),
                  ),
                ),
              ),
      );
    }

    return ChangeNotifierProvider.value(
      value: _appState,
      child: Consumer<AppState>(
        builder: (_, state, _) {
          final isRtl = AppLanguages.byCode(state.uiLang).isRtl;
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'BAYT AL-ILM — بيت العلم',
            theme: BaytTheme.lightTheme(),
            darkTheme: BaytTheme.darkTheme(),
            themeMode: state.themeMode,
            supportedLocales: const [
              Locale('en'),
              Locale('ar'),
              Locale('ur'),
              Locale('hi'),
              Locale('fa'),
              Locale('tr'),
              Locale('id'),
              Locale('fr'),
              Locale('bn'),
              Locale('ms'),
              Locale('de'),
              Locale('es'),
            ],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (_, child) => Directionality(
              textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            ),
            home: state.onboardingComplete ? const AppShell() : const OnboardingScreen(),
          );
        },
      ),
    );
  }
}
