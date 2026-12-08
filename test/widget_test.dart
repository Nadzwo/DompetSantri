import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:dompet_santri/data/database_helper.dart';
import 'package:dompet_santri/main.dart';
import 'package:dompet_santri/models/ringkasan.dart';
import 'package:dompet_santri/models/santri.dart';
import 'package:dompet_santri/models/transaksi.dart';
import 'package:dompet_santri/screens/about_screen.dart';
import 'package:dompet_santri/screens/pin_lock_screen.dart';
import 'package:dompet_santri/screens/transaksi_form_sheet.dart';
import 'package:dompet_santri/services/security_service.dart';
import 'package:dompet_santri/theme/app_theme.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  testWidgets('DompetSantriApp renders HomeScreen empty state cleanly', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    DatabaseHelper.instance = DatabaseHelper(customDbPath: inMemoryDatabasePath);

    await tester.runAsync(() async {
      await DatabaseHelper.instance.database;
    });

    await tester.pumpWidget(const DompetSantriApp());

    for (var i = 0; i < 15; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      if (find.text('Belum ada santri terdaftar').evaluate().isNotEmpty) {
        break;
      }
    }

    expect(find.text('Dompet Santri'), findsOneWidget);
    expect(find.text('Belum ada santri terdaftar'), findsOneWidget);
    expect(find.text('Tambah Santri Pertama'), findsOneWidget);

    await tester.runAsync(() async {
      await DatabaseHelper.instance.close();
    });
  });

  testWidgets('TransaksiFormSheet shows soft limit & talangan warnings', (WidgetTester tester) async {
    final info = SantriWithBalance(
      santri: Santri(
        id: 1,
        nama: 'Akmal',
        limitType: LimitType.daily,
        limitAmount: 15000,
        createdAt: DateTime(2026, 12, 8),
      ),
      saldo: 10000,
      pemakaianHariIni: 0,
      pemakaianMingguIni: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: TransaksiFormSheet(info: info, initialTipe: TipeTransaksi.ambil),
        ),
      ),
    );

    await tester.tap(find.text('Rp 20.000'));
    await tester.pump();

    expect(find.textContaining('Melebihi batas jajan Harian'), findsOneWidget);
    expect(find.textContaining('Talangan/Kasbon'), findsOneWidget);
  });

  testWidgets('PinLockScreen validates 4-digit PIN immediately', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await SecurityService.instance.setPin('1234');
    var unlocked = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: PinLockScreen(onUnlocked: () => unlocked = true),
      ),
    );
    await tester.pump();

    for (final d in ['1', '2', '3', '5']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pump();

    expect(unlocked, isFalse);
    expect(find.text('PIN tidak sesuai. Silakan coba lagi.'), findsOneWidget);

    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pump();

    expect(unlocked, isTrue);
  });

  testWidgets('AboutScreen shows version, credits, and patch notes', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AboutScreen(),
      ),
    );

    expect(find.text('Versi ${AboutScreen.appVersion}'), findsOneWidget);
    expect(find.text(AboutScreen.developerName), findsOneWidget);
    expect(find.text(AboutScreen.developerEmail), findsOneWidget);
    expect(find.text(AboutScreen.developerInstagram), findsOneWidget);

    await tester.scrollUntilVisible(find.text('v1.1.0'), 200);
    expect(find.text('v1.1.0'), findsOneWidget);
  });
}
