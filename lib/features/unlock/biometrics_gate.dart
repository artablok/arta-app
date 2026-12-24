library;

/// Biometric gate abstraction (local_auth behind this interface).
abstract class BiometricsGate {
  Future<bool> isAvailable();
  Future<bool> authenticate();
}

class NoopBiometrics implements BiometricsGate {
  @override
  Future<bool> isAvailable() async => false;
  @override
  Future<bool> authenticate() async => false;
}
