import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/report_provider.dart';
import '../services/supabase_service.dart';
import '../utils/constants.dart';
import 'admin/admin_dashboard_screen.dart';
import 'auth/login_screen.dart';
import 'citizen/citizen_home_screen.dart';

/// Écran de démarrage minimal : initialise les services puis redirige
/// immédiatement vers le bon écran (sans splash animé ni délai).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    final authProvider = context.read<AuthProvider>();
    final reportProvider = context.read<ReportProvider>();

    try {
      await SupabaseService.instance.init();
    } catch (e) {
      debugPrint("Erreur init Supabase : $e");
    }

    if (!mounted) return;

    bool keepLoggedIn = false;
    try {
      keepLoggedIn = await authProvider.restoreSession();
    } catch (e) {
      debugPrint("Erreur restoreSession : $e");
    }

    if (!mounted) return;

    try {
      reportProvider.initAutoSync();
    } catch (e) {
      debugPrint("Erreur initAutoSync : $e");
    }

    if (!mounted) return;

    if (SupabaseService.instance.passwordRecoveryPending) return;

    Widget destination;
    if (keepLoggedIn && authProvider.isAuthenticated) {
      destination = authProvider.isAdmin
          ? const AdminDashboardScreen()
          : const CitizenHomeScreen();
    } else {
      destination = const LoginScreen();
    }

    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => destination));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.primaryDarkBlue,
      body: Center(
        child: ClipOval(
          child: Image.asset(
            'assets/logo_canivalert.png',
            width: 96,
            height: 96,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}
