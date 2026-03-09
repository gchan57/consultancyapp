import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'screens/splash_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/history_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const GarageSenseApp());
}

class GarageSenseApp extends StatelessWidget {
  const GarageSenseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      initialRoute: '/',

      // ── Light ──────────────────────────────────────────────────────
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF7F8FA),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          foregroundColor: Color(0xFF111827),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          indicatorColor: const Color(0xFF2563EB).withOpacity(0.12),
        ),
        cardColor: Colors.white,
        dividerColor: const Color(0xFFF3F4F6),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: Color(0xFF2563EB),
        ),
      ),

      // ── Dark ───────────────────────────────────────────────────────
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E293B),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          foregroundColor: Color(0xFFF1F5F9),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFF1E293B),
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          indicatorColor: const Color(0xFF2563EB).withOpacity(0.25),
        ),
        cardColor: const Color(0xFF1E293B),
        dividerColor: const Color(0xFF1E293B),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: Color(0xFF2563EB),
        ),
      ),

      routes: {
        '/': (_) => const SplashScreen(),
        '/onboarding': (_) => const OnboardingScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/home') {
          final args = settings.arguments as Map<String, String>;
          return PageRouteBuilder(
            settings: settings,
            pageBuilder: (_, __, ___) => MainShell(
              userName: args['name'] ?? '',
              carName: args['car'] ?? '',
            ),
            transitionsBuilder: (_, anim, __, child) =>
                FadeTransition(opacity: anim, child: child),
            transitionDuration: const Duration(milliseconds: 400),
          );
        }
        return null;
      },
    );
  }
}

// ─── Main Shell ────────────────────────────────────────────────────────────────

class MainShell extends StatefulWidget {
  final String userName;
  final String carName;

  const MainShell({super.key, required this.userName, required this.carName});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  final _dbRef = FirebaseDatabase.instance.ref("garage_sense");

  void _openAddServiceSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddServiceSheet(dbRef: _dbRef, onSaved: _showResetDialog),
    );
  }

  void _showResetDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Reset History?"),
        content: const Text(
          "Service recorded. Do you want to clear all sensor logs and hourly history to start fresh?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Keep Data"),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await _dbRef.child("logs").remove();
              await _dbRef.child("history/hourly").remove();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("History cleared successfully")),
                );
              }
            },
            child: const Text("Clear History"),
          ),
        ],
      ),
    );
  }

  String get _appBarTitle {
    if (_selectedIndex == 0) {
      return "${widget.userName}'s ${widget.carName}";
    }
    return "Service History";
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _appBarTitle,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        actions: [
          // Small brand tag in top-right
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Text(
              "CAG",
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 15,
                letterSpacing: -0.5,
                color: cs.primary,
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          DashboardScreen(dbRef: _dbRef),
          HistoryScreen(dbRef: _dbRef),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        indicatorColor: cs.primary.withOpacity(isDark ? 0.25 : 0.12),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard, color: cs.primary),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: const Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history, color: cs.primary),
            label: 'History',
          ),
        ],
      ),
      floatingActionButton: _selectedIndex == 1
          ? FloatingActionButton(
              onPressed: _openAddServiceSheet,
              backgroundColor: cs.primary,
              foregroundColor: Colors.white,
              tooltip: "Log service",
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}
