import 'dart:io';
import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/pin_lock_screen.dart';
import 'services/fonnte_service.dart';
import 'services/security_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid || Platform.isIOS) {
    await FonnteService.instance.initializeWorkmanager();
  }
  runApp(const DompetSantriApp());
}

class DompetSantriApp extends StatelessWidget {
  const DompetSantriApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dompet Santri',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const _AppGate(),
    );
  }
}

class _AppGate extends StatefulWidget {
  const _AppGate();

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  bool _checking = true;
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    _checkLock();
  }

  Future<void> _checkLock() async {
    final pinEnabled = await SecurityService.instance.isPinEnabled();
    if (!mounted) return;
    setState(() {
      _locked = pinEnabled;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_locked) {
      return PinLockScreen(
        onUnlocked: () => setState(() => _locked = false),
      );
    }
    return const HomeScreen();
  }
}
