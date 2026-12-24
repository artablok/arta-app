library;

import '../../core/storage/secure_vault.dart';
import 'biometrics_gate.dart';

/// PIN gate over secure storage + optional biometrics.
class PinGate {
  final SecureKeyVault _vault;
  final BiometricsGate _biometrics;
  PinGate({SecureKeyVault? vault, BiometricsGate? biometrics})
      : _vault = vault ?? SecureKeyVault(),
        _biometrics = biometrics ?? NoopBiometrics();

  Future<bool> needsPin() => _vault.hasPin();

  Future<void> setPin(String pin) => _vault.setPin(pin);

  Future<bool> verify(String pin) => _vault.verifyPin(pin);

  Future<bool> biometricsAvailable() => _biometrics.isAvailable();

  Future<bool> authenticateWithBiometrics() => _biometrics.authenticate();
}
