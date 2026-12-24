library;

// Flutter 3.50 deprecates material in favor of material_ui; migration is
// out of scope for stage 1.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/storage/secure_vault.dart';
import '../onboarding/wallet_controller.dart';

/// Wallet home (stage-1 shell): address display, key export with warning,
/// forget-key action. Balance/staking/faucet flows land in the next PR.
class HomeScreen extends StatefulWidget {
  final WalletController controller;
  final WalletState state;
  final String Function(String key) t;
  final VoidCallback onForget;

  const HomeScreen({
    super.key,
    required this.controller,
    required this.state,
    required this.t,
    required this.onForget,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showKey = false;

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
              const SizedBox(height: 24),
              Text(t('welcomeTitle'),
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SelectableText(
                    widget.state.account.address,
                    style: const TextStyle(fontFamily: 'monospace'),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => setState(() => _showKey = !_showKey),
                child: Text(t('showKey')),
              ),
              if (_showKey)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SelectableText(
                      base64EncodeShim(widget.state.account.privateKey),
                      style: const TextStyle(
                          fontFamily: 'monospace', fontSize: 12),
                    ),
                  ),
                ),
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
