library;

// Flutter 3.50 deprecates material in favor of material_ui; migration is
// out of scope for stage 1.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'wallet_controller.dart';

/// First-run screen: create a fresh wallet (24 words, shown once with a
/// mandatory written-down confirmation) or restore from words / base64 key.
class OnboardingScreen extends StatefulWidget {
  final WalletController controller;
  final Future<void> Function(WalletState state) onCreated;
  final String Function(String key) t;

  const OnboardingScreen({
    super.key,
    required this.controller,
    required this.onCreated,
    required this.t,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  WalletState? _pendingState;
  String? _newWords;
  bool _wroteDown = false;
  bool _busy = false;
  String? _error;
  final _restoreCtrl = TextEditingController();

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final (state, words) = await widget.controller.createWallet();
      setState(() {
        _pendingState = state;
        _newWords = words;
        _busy = false;
      });
    } catch (e) {
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _continue() async {
    final state = _pendingState;
    if (state == null) return;
    setState(() => _busy = true);
    try {
      await widget.onCreated(state);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final state = await widget.controller.restore(_restoreCtrl.text);
      await widget.onCreated(state);
    } on FormatException {
      setState(() {
        _busy = false;
        _error = widget.t('invalidInput');
      });
    } catch (e) {
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Text(t('welcomeTitle'),
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(t('welcomeSubtitle'),
                  style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 24),
              if (_newWords == null) ...[
                FilledButton(
                  onPressed: _busy ? null : _create,
                  child: Text(t('createWallet')),
                ),
                const SizedBox(height: 24),
                Text(t('restore'),
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                TextField(
                  controller: _restoreCtrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: t('restoreHint'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: _busy ? null : _restore,
                  child: Text(t('unlockBtn')),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE7E0D2)),
                  ),
                  child: SelectableText(
                    _newWords!,
                    style: const TextStyle(
                        fontSize: 18, height: 1.5, fontFamily: 'monospace'),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  t('writeWords'),
                  style: const TextStyle(
                      color: Color(0xFFEA580C), fontWeight: FontWeight.w600),
                ),
                CheckboxListTile(
                  value: _wroteDown,
                  onChanged: (v) => setState(() => _wroteDown = v ?? false),
                  title: Text(t('wroteDown')),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                FilledButton(
                  onPressed: _wroteDown && !_busy ? _continue : null,
                  child: Text(t('continueBtn')),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
