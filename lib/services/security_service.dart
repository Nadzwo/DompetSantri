import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecurityService {
  SecurityService._();
  static final SecurityService instance = SecurityService._();

  static const _pinEnabledKey = 'security_pin_enabled';
  static const _pinValueKey = 'security_pin_value';
  static const _biometricEnabledKey = 'security_biometric_enabled';

  final LocalAuthentication _localAuth = LocalAuthentication();

  Future<bool> isPinEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_pinEnabledKey) ?? false;
    final pin = prefs.getString(_pinValueKey) ?? '';
    return enabled && pin.length >= 4;
  }

  Future<bool> isBiometricEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_biometricEnabledKey) ?? false;
  }

  Future<bool> canUseBiometrics() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      return supported && canCheck;
    } catch (_) {
      return false;
    }
  }

  Future<void> setPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinValueKey, pin);
    await prefs.setBool(_pinEnabledKey, true);
  }

  Future<void> disablePin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pinEnabledKey, false);
    await prefs.setBool(_biometricEnabledKey, false);
    await prefs.remove(_pinValueKey);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricEnabledKey, enabled);
  }

  Future<int> getPinLength() async {
    final prefs = await SharedPreferences.getInstance();
    final pin = prefs.getString(_pinValueKey) ?? '';
    return pin.isEmpty ? 4 : pin.length;
  }

  Future<bool> verifyPin(String input) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_pinValueKey) ?? '';
    return saved.isNotEmpty && saved == input;
  }

  Future<bool> authenticateBiometric() async {
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Buka kunci Dompet Santri dengan sidik jari',
      );
    } catch (_) {
      return false;
    }
  }
}
