import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import '../data/database_helper.dart';
import '../models/ringkasan.dart';
import '../models/transaksi.dart';
import 'format_helper.dart';
import 'profile_service.dart';

const String fonnteWeeklyTaskName = 'dompet_santri_fonnte_weekly';

@pragma('vm:entry-point')
void fonnteCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await FonnteService.instance.runScheduledCheckIfDue();
      return true;
    } catch (_) {
      return false;
    }
  });
}

class FonnteSettings {
  const FonnteSettings({
    required this.token,
    required this.autoWeeklyEnabled,
    required this.weekday,
    required this.hour,
    required this.lastSentDate,
  });

  final String token;
  final bool autoWeeklyEnabled;
  final int weekday; // 1 = Senin .. 7 = Ahad
  final int hour; // 0..23
  final String lastSentDate;
}

class BatchSendResult {
  const BatchSendResult({
    required this.sentCount,
    required this.skippedNoWa,
    required this.failedNames,
  });

  final int sentCount;
  final int skippedNoWa;
  final List<String> failedNames;
}

class FonnteService {
  FonnteService._();
  static final FonnteService instance = FonnteService._();

  static const _tokenKey = 'fonnte_api_token';
  static const _autoEnabledKey = 'fonnte_auto_weekly_enabled';
  static const _weekdayKey = 'fonnte_auto_weekday';
  static const _hourKey = 'fonnte_auto_hour';
  static const _lastWeekKey = 'fonnte_last_sent_week_key';
  static const _lastSentDateKey = 'fonnte_last_sent_date';

  static final Uri _endpoint = Uri.parse('https://api.fonnte.com/send');

  Future<FonnteSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return FonnteSettings(
      token: prefs.getString(_tokenKey) ?? '',
      autoWeeklyEnabled: prefs.getBool(_autoEnabledKey) ?? false,
      weekday: prefs.getInt(_weekdayKey) ?? DateTime.sunday,
      hour: prefs.getInt(_hourKey) ?? 16,
      lastSentDate: prefs.getString(_lastSentDateKey) ?? '',
    );
  }

  Future<void> saveSettings({
    required String token,
    required bool autoWeeklyEnabled,
    required int weekday,
    required int hour,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token.trim());
    await prefs.setBool(_autoEnabledKey, autoWeeklyEnabled);
    await prefs.setInt(_weekdayKey, weekday);
    await prefs.setInt(_hourKey, hour);

    if (autoWeeklyEnabled && token.trim().isNotEmpty) {
      await registerWeeklySchedule();
    } else {
      await cancelWeeklySchedule();
    }
  }

  Future<void> initializeWorkmanager() async {
    await Workmanager().initialize(fonnteCallbackDispatcher);
  }

  Future<void> registerWeeklySchedule() async {
    await Workmanager().registerPeriodicTask(
      fonnteWeeklyTaskName,
      fonnteWeeklyTaskName,
      frequency: const Duration(hours: 6),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }

  Future<void> cancelWeeklySchedule() async {
    await Workmanager().cancelByUniqueName(fonnteWeeklyTaskName);
  }

  String _isoWeekKey(DateTime dt) {
    final dayOfYear = int.parse(
      '${dt.difference(DateTime(dt.year, 1, 1)).inDays + 1}',
    );
    final week = ((dayOfYear - dt.weekday + 10) / 7).floor();
    return '${dt.year}-W$week';
  }

  Future<void> runScheduledCheckIfDue() async {
    final settings = await loadSettings();
    if (!settings.autoWeeklyEnabled || settings.token.isEmpty) return;

    final now = DateTime.now();
    if (now.weekday != settings.weekday || now.hour < settings.hour) return;

    final prefs = await SharedPreferences.getInstance();
    final weekKey = _isoWeekKey(now);
    if (prefs.getString(_lastWeekKey) == weekKey) return;

    final result = await sendWeeklyBatch();
    if (result.sentCount > 0) {
      await prefs.setString(_lastWeekKey, weekKey);
      await prefs.setString(_lastSentDateKey, FormatHelper.tanggalPendek(now));
    }
  }

  Future<(bool ok, String message)> sendMessage({
    required String token,
    required String targetNumber,
    required String message,
  }) async {
    final normalized = FormatHelper.normalisasiWa(targetNumber);
    if (normalized.isEmpty) {
      return (false, 'Nomor WhatsApp tidak valid.');
    }

    final response = await http.post(
      _endpoint,
      headers: {'Authorization': token},
      body: {
        'target': normalized,
        'message': message,
        'countryCode': '62',
      },
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      return (false, 'HTTP ${response.statusCode}: ${response.body}');
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final status = decoded['status'] == true;
        final reason = (decoded['reason'] ?? decoded['detail'] ?? '').toString();
        return (status, reason.isEmpty ? 'Terkirim' : reason);
      }
    } catch (_) {
      // Abaikan jika body bukan JSON standar
    }
    return (true, 'Terkirim');
  }

  Future<(bool ok, String message)> sendToSantri({
    required SantriWithBalance info,
    required List<Transaksi> transaksiList,
  }) async {
    final settings = await loadSettings();
    if (settings.token.isEmpty) {
      return (false, 'Token Fonnte belum diatur di Pengaturan.');
    }
    if (info.santri.noWaOrtu.trim().isEmpty) {
      return (false, 'Nomor WhatsApp orangtua belum diisi.');
    }
    final customTemplate = await FormatHelper.loadWaTemplate();
    final profile = await ProfileService.instance.loadProfile();
    final text = FormatHelper.buatRekapWhatsApp(
      info: info,
      transaksiTerbaru: transaksiList,
      customTemplate: customTemplate,
      profile: profile,
    );
    return sendMessage(
      token: settings.token,
      targetNumber: info.santri.noWaOrtu,
      message: text,
    );
  }

  Future<BatchSendResult> sendWeeklyBatch({
    void Function(int current, int total, String namaSantri)? onProgress,
  }) async {
    final settings = await loadSettings();
    if (settings.token.isEmpty) {
      throw StateError('Token Fonnte belum diisi di Pengaturan.');
    }

    final db = DatabaseHelper.instance;
    final allSantri = await db.getAllSantriWithBalance();
    final withWa =
        allSantri.where((s) => s.santri.noWaOrtu.trim().isNotEmpty).toList();
    final skippedNoWa = allSantri.length - withWa.length;

    final customTemplate = await FormatHelper.loadWaTemplate();
    final profile = await ProfileService.instance.loadProfile();
    var sentCount = 0;
    final failedNames = <String>[];

    for (var i = 0; i < withWa.length; i++) {
      final info = withWa[i];
      onProgress?.call(i + 1, withWa.length, info.santri.nama);

      final txs = await db.getTransaksiBySantri(info.santri.id!);
      final text = FormatHelper.buatRekapWhatsApp(
        info: info,
        transaksiTerbaru: txs,
        customTemplate: customTemplate,
        profile: profile,
      );
      final (ok, _) = await sendMessage(
        token: settings.token,
        targetNumber: info.santri.noWaOrtu,
        message: text,
      );

      if (ok) {
        sentCount++;
      } else {
        failedNames.add(info.santri.nama);
      }

      // Jeda 5 detik antar pesan untuk mengurangi risiko pembatasan WA
      if (i < withWa.length - 1) {
        await Future<void>.delayed(const Duration(seconds: 5));
      }
    }

    if (sentCount > 0) {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      await prefs.setString(_lastWeekKey, _isoWeekKey(now));
      await prefs.setString(_lastSentDateKey, FormatHelper.tanggalPendek(now));
    }

    return BatchSendResult(
      sentCount: sentCount,
      skippedNoWa: skippedNoWa,
      failedNames: failedNames,
    );
  }
}
