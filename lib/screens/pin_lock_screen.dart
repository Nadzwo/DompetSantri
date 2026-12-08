import 'package:flutter/material.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';

class PinLockScreen extends StatefulWidget {
  const PinLockScreen({
    super.key,
    required this.onUnlocked,
  });

  final VoidCallback onUnlocked;

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _pin = '';
  String? _error;
  bool _biometricAvailable = false;
  bool _checking = false;
  int _expectedLength = 4;

  @override
  void initState() {
    super.initState();
    _initLockState();
  }

  Future<void> _initLockState() async {
    final pinLen = await SecurityService.instance.getPinLength();
    final bioEnabled = await SecurityService.instance.isBiometricEnabled();
    final canBio = await SecurityService.instance.canUseBiometrics();
    if (!mounted) return;
    setState(() {
      _expectedLength = pinLen;
      _biometricAvailable = bioEnabled && canBio;
    });
    if (_biometricAvailable) {
      _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    final ok = await SecurityService.instance.authenticateBiometric();
    if (ok && mounted) {
      widget.onUnlocked();
    }
  }

  Future<void> _onDigitTap(String digit) async {
    if (_checking || _pin.length >= _expectedLength) return;
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length == _expectedLength) {
      _checking = true;
      final valid = await SecurityService.instance.verifyPin(_pin);
      if (!mounted) return;
      _checking = false;
      if (valid) {
        widget.onUnlocked();
      } else {
        setState(() {
          _pin = '';
          _error = 'PIN tidak sesuai. Silakan coba lagi.';
        });
      }
    }
  }

  Future<void> _onSubmitTap() async {
    if (_pin.length < 4) {
      setState(() => _error = 'Masukkan minimal 4 digit PIN.');
      return;
    }
    final valid = await SecurityService.instance.verifyPin(_pin);
    if (!mounted) return;
    if (valid) {
      widget.onUnlocked();
    } else {
      setState(() {
        _pin = '';
        _error = 'PIN tidak sesuai. Silakan coba lagi.';
      });
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const ExcludeSemantics(
                    child: Icon(
                      Icons.lock_outline_rounded,
                      size: 40,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    header: true,
                    child: const Text(
                      'Dompet Santri Terkunci',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Masukkan PIN untuk membuka catatan kas',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppTheme.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Semantics(
                    label: 'PIN terisi ${_pin.length} dari $_expectedLength angka',
                    child: ExcludeSemantics(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        children: List.generate(_expectedLength, (index) {
                          final filled = index < _pin.length;
                          return Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: filled ? AppTheme.primary : Colors.transparent,
                              border: Border.all(
                                color: filled ? AppTheme.primary : AppTheme.textSecondary,
                                width: 1.5,
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_error != null)
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.expenseBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline, size: 16, color: AppTheme.expenseRed),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: AppTheme.expenseRed,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 32),
                  const SizedBox(height: 16),
                  _buildKeypad(),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _onSubmitTap,
                      child: const Text('Buka Kunci'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeypad() {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];

    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: row.map((d) => _digitButton(d)).toList(),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            SizedBox(
              width: 72,
              height: 56,
              child: _biometricAvailable
                  ? IconButton(
                      onPressed: _tryBiometric,
                      tooltip: 'Gunakan sidik jari',
                      icon: const Icon(Icons.fingerprint, size: 28, color: AppTheme.primary),
                    )
                  : const SizedBox.shrink(),
            ),
            _digitButton('0'),
            SizedBox(
              width: 72,
              height: 56,
              child: IconButton(
                onPressed: _onBackspace,
                tooltip: 'Hapus satu angka',
                icon: const Icon(Icons.backspace_outlined, color: AppTheme.textPrimary),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _digitButton(String digit) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 72, minHeight: 56),
      child: OutlinedButton(
        onPressed: () => _onDigitTap(digit),
        style: OutlinedButton.styleFrom(
          backgroundColor: AppTheme.surface,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(
          digit,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
