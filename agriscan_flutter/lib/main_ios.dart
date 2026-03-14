import 'package:flutter/cupertino.dart';
import 'screens/ios/splash_screen_ios.dart';
import 'screens/ios/home_screen_ios.dart';
import 'screens/ios/scan_screen_ios.dart';
import 'screens/ios/results_screen_ios.dart';

/// AgriScan AI — iOS entry point
/// Uses CupertinoApp for native iOS feel
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AgriScanIosApp());
}

class AgriScanIosApp extends StatelessWidget {
  const AgriScanIosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      title: 'AgriScan AI',
      theme: const CupertinoThemeData(
        primaryColor: Color(0xFF1A6B3A),
        scaffoldBackgroundColor: Color(0xFFF2F2F7),
        brightness: Brightness.light,
        textTheme: CupertinoTextThemeData(
          primaryColor: Color(0xFF1A6B3A),
          navTitleTextStyle: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Color(0xFF000000),
          ),
          navLargeTitleTextStyle: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w700,
            color: Color(0xFF000000),
          ),
        ),
      ),
      initialRoute: '/',
      routes: {
        '/': (_) => const SplashScreenIos(),
        '/home_ios': (_) => const HomeScreenIos(),
        '/scan_ios': (_) => const ScanScreenIos(),
        '/results_ios': (_) => const ResultsScreenIos(),
      },
    );
  }
}
