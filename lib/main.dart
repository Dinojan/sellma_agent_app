import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'screens/customer_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/otp_screen.dart';
import 'screens/payment_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/splash_screen.dart';
import 'sync/sync_service.dart';
// 773884342 773884342
// ln1077 2025-10-27 18:54:14 563
void main() async {
// INITIALIZE HIVE
  await Hive.initFlutter();

  // Open the user box (safe even if not used yet)
  await Hive.openBox('user_prefs');
  await Hive.openBox('customer_data');
  await Hive.openBox('loans_data');
  SyncService().startAutoSync();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Loan Manager Pro',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
        fontFamily: 'Poppins',
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
        '/otp': (context) => const OTPScreen(),
        '/home': (context) => const MainNavigationScreen(),
        '/customers': (context) {
          final args = ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
          return CustomerScreen(
            initialTabIndex: args?['tabIndex'] ?? 0,
            initialLoanFilter: args?['filter'],
          );
        },
      },
      debugShowCheckedModeBanner: false,
    );
  }
}
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  int _currentIndex = 0;

  // Connectivity (v7+)
  final Connectivity _connectivity = Connectivity();
  late StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;

  bool _isOnline = true;
  Timer? _debounceTimer;
  static const Duration _debounce = Duration(milliseconds: 600);

  final List<Widget> _screens = const [
    HomeScreen(),
    CustomerScreen(),
    PaymentScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initConnectivity();
    _startConnectivityMonitoring();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription.cancel();
    _debounceTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkConnectionManually();
    }
  }

  // ────────────────────── Connectivity Setup ──────────────────────
  Future<void> _initConnectivity() async {
    try {
      final result = await _connectivity.checkConnectivity();
      _updateConnectionStatus(result);
    } catch (e) {
      debugPrint("Init error: $e");
      if (mounted) setState(() => _isOnline = false);
    }
  }

  void _startConnectivityMonitoring() {
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
          (List<ConnectivityResult> results) => _updateConnectionStatus(results),
      onError: (error) {
        debugPrint("Stream error: $error");
        if (mounted) setState(() => _isOnline = false);
      },
    );
  }

  // ────────────────────── Core Logic ──────────────────────
  void _updateConnectionStatus(List<ConnectivityResult> results) {
    final hasNetwork = results.isNotEmpty &&
        results.any((r) => r != ConnectivityResult.none);

    _debounceTimer?.cancel();

    _debounceTimer = Timer(_debounce, () async {
      final bool realInternet = hasNetwork ? await _verifyInternet() : false;

      if (_isOnline != realInternet && mounted) {
        setState(() => _isOnline = realInternet);
      }
    });
  }

  Future<bool> _verifyInternet() async {
    try {
      final result = await InternetAddress.lookup('8.8.8.8')
          .timeout(const Duration(seconds: 3));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> _checkConnectionManually() async {
    try {
      final result = await _connectivity.checkConnectivity();
      _updateConnectionStatus(result);
    } catch (e) {
      debugPrint("Manual check error: $e");
    }
  }

  // ────────────────────── UI ──────────────────────
  @override
  Widget build(BuildContext context) {
    final gradient = [
      Colors.blue.shade600,
      Colors.blue.shade700,
      Colors.blue.shade600,
    ];

    return Scaffold(
      body: Stack(
        children: [
          // Main Content
          _screens[_currentIndex],

          // Offline Status Bar (Only at Top)
          AnimatedSlide(
            offset: _isOnline ? const Offset(0, -1) : Offset.zero,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            child: Container(
              // Fixed height
              height: MediaQuery.of(context).padding.top + 48,
              color: Colors.red.shade700,
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top,
                left: 16,
                right: 16,
                bottom: 8,
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wifi_off, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'No internet connection',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _gradientNavBar(gradient),
    );
  }

  Widget _gradientNavBar(List<Color> colors) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 15,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        backgroundColor: Colors.transparent,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.white,
        unselectedItemColor: Colors.white.withOpacity(0.7),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Customers'),
          BottomNavigationBarItem(icon: Icon(Icons.payment), label: 'Payments'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}