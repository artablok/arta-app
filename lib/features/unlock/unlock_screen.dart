library;

// Flutter 3.50 deprecates material in favor of material_ui; migration is
// out of scope for stage 1.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'pin_gate.dart';

/// App access gate: set PIN on first use, verify PIN (or biometrics) after.
class UnlockScreen extends StatefulWidget {
  final PinGate pinGate;
  final String Function(String key) t;
  final VoidCallback onUnlocked;
  final VoidCallback onForget;

  const UnlockScreen({
    super.key,
    required this.pinGate,
    required this.t,
    required this.onUnlocked,
    required this.onForget,
  });

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _pinCtrl = TextEditingController();
  bool _busy = false;
  String? _error;
  bool? _needsPin;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final needs = await widget.pinGate.needsPin();
    setState(() => _needsPin = needs);
    if (!needs) {
      _unlock();
    } else if (await widget.pinGate.biometricsAvailable()) {
      final ok = await widget.pinGate.authenticateWithBiometrics();
      if (ok) _unlock();
    }
  }

  Future<void> _unlock() async {
    widget.onUnlocked();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_needsPin!) {
        final ok = await widget.pinGate.verify(_pinCtrl.text);
        if (!ok) {
          setState(() {
            _busy = false;
            _error = widget.t('wrongPin');
          });
          return;
        }
      } else {
        await widget.pinGate.setPin(_pinCtrl.text);
      }
      _unlock();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 48),
              Text(t('welcomeTitle'),
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 24),
              if (_needsPin == null)
                const Center(child: CircularProgressIndicator())
              else ...[
                TextField(
                  controller: _pinCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: _needsPin! ? t('unlockBtn') : t('setPin'),
                    border: const OutlineInputBorder(),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(t('unlockBtn')),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const Spacer(),
              TextButton(
                onPressed: widget.onForget,
                child: Text(t('forgetKey'),
                    style: const TextStyle(color: Colors.black38)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
