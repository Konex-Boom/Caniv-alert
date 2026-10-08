import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/auth/reset_password_screen.dart';
import 'screens/auth/login_screen.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:sqflite/sqflite.dart';

import 'providers/auth_provider.dart';
import 'providers/report_provider.dart';
import 'screens/splash_screen.dart';
import 'services/supabase_service.dart';
import 'utils/constants.dart';
import 'utils/theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  await SupabaseService.instance.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ReportProvider()),
      ],
      child: const CanivAlertApp(),
    ),
  );
}

class CanivAlertApp extends StatefulWidget {
  const CanivAlertApp({super.key});

  @override
  State<CanivAlertApp> createState() => _CanivAlertAppState();
}

class _CanivAlertAppState extends State<CanivAlertApp> {
  final _navigator = GlobalKey<NavigatorState>();
  StreamSubscription<AuthState>? _authSubscription;
  bool _recoveryOpen = false;

  @override
  void initState() {
    super.initState();
    _authSubscription = SupabaseService.instance.client?.auth.onAuthStateChange
        .listen((state) {
          if (state.event == AuthChangeEvent.passwordRecovery) _openRecovery();
        });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (SupabaseService.instance.passwordRecoveryPending) _openRecovery();
    });
  }

  void _openRecovery() {
    if (_recoveryOpen || !mounted) return;
    _recoveryOpen = true;
    context.read<AuthProvider>().clearCachedIdentity();
    context.read<ReportProvider>().resetSession();
    // Replace the old session's screens before changing its credentials.
    _navigator.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
    _navigator.currentState
        ?.push(MaterialPageRoute(builder: (_) => const ResetPasswordScreen()))
        .whenComplete(() {
          _recoveryOpen = false;
          SupabaseService.instance.passwordRecoveryPending = false;
        });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const SplashScreen(),
    );
  }
}
