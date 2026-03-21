import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/scan_provider.dart';
import 'theme/m3_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/android/home_screen_m3.dart';
import 'screens/android/scan_screen_m3.dart';
import 'screens/android/results_screen_m3.dart';
import 'screens/chat_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/market_screen.dart';

/// Android M3 entry point — Material Design 3, farmer-optimized
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ScanProvider()..init()),
      ],
      child: const AgriScanAndroidApp(),
    ),
  );
}

class AgriScanAndroidApp extends StatelessWidget {
  const AgriScanAndroidApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'AgriScan AI',
        debugShowCheckedModeBanner: false,
        theme: AgriM3Theme.theme,
        initialRoute: '/splash',
        routes: {
          '/splash': (_) => const SplashScreen(),
          '/onboarding': (_) => const OnboardingScreen(),
          '/home': (_) => const HomeScreenM3(),
          '/scan': (_) => const ScanScreenM3(),
          '/results': (_) => const ResultsScreenM3(),
          '/chat': (_) => const ChatScreen(),
          '/notifications': (_) => const NotificationsScreen(),
          '/mandi': (_) => const MarketScreen(),
        },
      );
}
