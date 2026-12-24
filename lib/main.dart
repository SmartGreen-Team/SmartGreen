import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'models/greenhouse_models.dart';
import 'services/auth_service.dart';
import 'services/connectivity_service.dart';
import 'services/greenhouse_service.dart';
import 'theme/app_colors.dart';
import 'screens/login_screen.dart';
import 'screens/no_greenhouse_screen.dart';
import 'screens/no_connection_screen.dart';
import 'screens/home_screen.dart';
import 'screens/control_screen.dart';
import 'screens/plants_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/history_screen.dart';
import 'screens/alerts_screen.dart';
import 'screens/alert_detail_screen.dart';
import 'screens/settings_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (kIsWeb) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.web);
    } else {
      await Firebase.initializeApp();
    }
  } catch (e) {
    debugPrint('Firebase initialization note (using local cache if offline): $e');
  }
  runApp(const SmartGreenApp());
}

class SmartGreenApp extends StatefulWidget {
  const SmartGreenApp({super.key});

  @override
  State<SmartGreenApp> createState() => _SmartGreenAppState();
}

class _SmartGreenAppState extends State<SmartGreenApp> {
  final AuthService _authService = AuthService();
  final GreenhouseService _greenhouseService = GreenhouseService();

  AppUser? _currentUser;
  bool _isLoadingGreenhouse = false;
  bool _hasGreenhouse = false;

  Future<void> _handleLogin(AppUser user) async {
    setState(() {
      _currentUser = user;
      _isLoadingGreenhouse = true;
    });

    final bool found = await _greenhouseService.bindUser(user);
    if (!mounted) return;

    setState(() {
      _hasGreenhouse = found;
      _isLoadingGreenhouse = false;
    });
  }

  Future<void> _handleLogout() async {
    await _greenhouseService.clearUser();
    await _authService.signOut();
    if (!mounted) return;
    setState(() {
      _currentUser = null;
      _hasGreenhouse = false;
      _isLoadingGreenhouse = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget homeWidget;
    if (_currentUser == null) {
      homeWidget = LoginScreen(onLoginSuccess: _handleLogin);
    } else if (_isLoadingGreenhouse) {
      homeWidget = const Scaffold(
        backgroundColor: AppColors.creamBackground,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: AppColors.freshGreen),
              SizedBox(height: 16),
              Text(
                'Loading your greenhouse...',
                style: TextStyle(
                  color: AppColors.primaryGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    } else if (!_hasGreenhouse) {
      homeWidget = NoGreenhouseScreen(
        user: _currentUser!,
        onLogout: _handleLogout,
      );
    } else {
      homeWidget = MainNavigationShell(
        user: _currentUser!,
        onLogout: _handleLogout,
      );
    }

    return MaterialApp(
      title: 'SmartGreen',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Nunito',
        scaffoldBackgroundColor: AppColors.creamBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.freshGreen,
          primary: AppColors.primaryGreen,
          surface: AppColors.creamBackground,
        ),
      ),
      home: homeWidget,
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  final AppUser user;
  final VoidCallback onLogout;

  const MainNavigationShell({
    super.key,
    required this.user,
    required this.onLogout,
  });

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  final GreenhouseService _service = GreenhouseService();
  final ConnectivityService _connectivity = ConnectivityService();

  int _currentIndex = 0;
  bool _isOnline = true;
  AlertNotice? _activeAlertBanner;

  StreamSubscription<bool>? _connSub;
  StreamSubscription<AlertNotice>? _alertSub;
  StreamSubscription<String>? _autoSub;

  @override
  void initState() {
    super.initState();
    _isOnline = _connectivity.isOnline;

    // M8: Listen to automatic online/offline recovery
    _connSub = _connectivity.onStatusChanged.listen((online) {
      if (!mounted) return;
      final bool recovered = !_isOnline && online;
      setState(() => _isOnline = online);
      if (recovered) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Connection restored! Live Firestore sync resumed.'),
            backgroundColor: AppColors.freshGreen,
            duration: Duration(seconds: 3),
          ),
        );
      }
    });

    // M5: Listen to live out-of-range alerts globally on EVERY screen!
    _alertSub = _service.getLiveAlertBannerStream().listen((alert) {
      if (!mounted) return;
      setState(() => _activeAlertBanner = alert);
    });

    // M4: Announce automatic rule triggers clearly to the user
    _autoSub = _service.getAutomationNoticeStream().listen((msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.primaryGreen,
          duration: const Duration(seconds: 3),
        ),
      );
    });
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _alertSub?.cancel();
    _autoSub?.cancel();
    super.dispose();
  }

  void _switchTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _openAlerts() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AlertsScreen()),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          user: widget.user,
          onLogout: () {
            Navigator.pop(context);
            widget.onLogout();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      HomeScreen(
        user: widget.user,
        onOpenAlerts: _openAlerts,
        onOpenControl: () => _switchTab(2),
        onOpenHistory: () => _switchTab(4),
        onOpenInsights: () => _switchTab(3),
        onOpenSettings: _openSettings,
      ),
      const PlantsScreen(),
      const ControlScreen(),
      const InsightsScreen(),
      const HistoryScreen(),
    ];

    return Scaffold(
      body: Column(
        children: [
          // M8 Global Offline Banner (appears automatically on lost internet!)
          if (!_isOnline)
            SafeArea(
              bottom: false,
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const NoConnectionScreen()),
                  );
                },
                child: Container(
                  width: double.infinity,
                  color: AppColors.warningText,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  child: const Row(
                    children: [
                      Icon(Icons.wifi_off_rounded,
                          color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'No connection to greenhouse · Showing cached data (auto-reconnecting...)',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right, color: Colors.white, size: 18),
                    ],
                  ),
                ),
              ),
            ),

          // M5 Global Live In-App Alert Banner (tapping opens AlertDetailScreen!)
          if (_activeAlertBanner != null)
            SafeArea(
              top: _isOnline,
              bottom: false,
              child: InkWell(
                onTap: () {
                  final alert = _activeAlertBanner!;
                  setState(() => _activeAlertBanner = null);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AlertDetailScreen(alert: alert),
                    ),
                  );
                },
                child: Container(
                  width: double.infinity,
                  color: _activeAlertBanner!.type == 'critical'
                      ? AppColors.criticalText
                      : AppColors.primaryGreen,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.notifications_active,
                          color: AppColors.sunnyYellow, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _activeAlertBanner!.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                            const Text(
                              'Tap to open alert & take action',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.close,
                            color: Colors.white70, size: 18),
                        onPressed: () {
                          setState(() => _activeAlertBanner = null);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: screens,
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) {
          setState(() {
            _currentIndex = idx;
          });
        },
        backgroundColor: Colors.white,
        indicatorColor: AppColors.softGreen,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.freshGreen),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.eco_outlined),
            selectedIcon: Icon(Icons.eco, color: AppColors.freshGreen),
            label: 'Plants',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune, color: AppColors.freshGreen),
            label: 'Control',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights, color: AppColors.freshGreen),
            label: 'Insights',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history, color: AppColors.freshGreen),
            label: 'History',
          ),
        ],
      ),
    );
  }
}
