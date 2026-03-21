import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/splash_screen.dart';
import 'screens/agriscan_lens_screen.dart';
import 'screens/home_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/live_camera_screen.dart';
import 'screens/result_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/market_screen.dart';
import 'screens/drone/drone_screen.dart';
import 'screens/officer/officer_login_screen.dart';
import 'screens/officer/officer_dashboard_screen.dart';
import 'providers/scan_provider.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ScanProvider()),
      ],
      child: const AgriScanApp(),
    ),
  );
}

class AgriScanApp extends StatelessWidget {
  const AgriScanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AgriScan AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1B5E20),
        useMaterial3: true,
      ),
      initialRoute: '/',
      routes: {
        '/': (_) => const SplashScreen(),
        '/home': (_) => const HomeScreen(),
        '/lens': (_) => const AgriScanLensScreen(),
        '/scan': (_) => const ScanScreen(),
        '/live-scan': (_) => const LiveCameraScreen(),
        '/results': (_) => const ResultScreen(),
        '/chat': (_) => const ChatScreen(),
        '/mandi': (_) => const MarketScreen(),
        '/drone': (_) => const DroneScreen(),
        '/officer': (_) => const OfficerLoginScreen(),
        '/officer/dashboard': (_) => const OfficerDashboardScreen(),
      },
    );
  }
}
