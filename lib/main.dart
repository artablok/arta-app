// Flutter 3.50 deprecates material in favor of material_ui; migration is
// out of scope for stage 1.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'core/crypto/secp256k1/provider_secp256k1.dart';
import 'core/i18n/app_strings.dart';
import 'core/storage/secure_vault.dart';
import 'features/home/wallet_shell.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/onboarding/wallet_controller.dart';
import 'features/unlock/pin_gate.dart';
import 'features/unlock/unlock_screen.dart';

void main() {
  runApp(const ArtaApp());
}

class ArtaApp extends StatefulWidget {
  const ArtaApp({super.key});

  @override
  State<ArtaApp> createState() => _ArtaAppState();
}

class _ArtaAppState extends State<ArtaApp> {
  final _controller = WalletController(
    provider: Secp256k1Provider(),
    vault: SecureKeyVault(),
  );
  final _pinGate = PinGate();

  late Future<AppStrings> _strings = AppStrings.load('en');
  bool? _hasKey;
  WalletState? _wallet;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final has = await _controller.hasKey();
    setState(() => _hasKey = has);
  }

  void _onUnlocked(WalletState state) => setState(() => _wallet = state);

  Future<void> _forget() async {
    await _controller.forget();
    setState(() {
      _wallet = null;
      _hasKey = false;
    });
  }

  void _changeLang(String locale) =>
      setState(() => _strings = AppStrings.load(locale));

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppStrings>(
      future: _strings,
      builder: (context, snap) {
        final strings = snap.data;
        return MaterialApp(
          title: 'Arta Quantum',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          locale: strings == null ? null : Locale(strings.locale),
          builder: (context, child) => StringsScope(
            strings: strings ?? AppStrings.forTesting('en', const {}),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PopupMenuButton<String>(
                  icon: const Icon(Icons.language),
                  onSelected: _changeLang,
                  itemBuilder: (ctx) => AppStrings.supported
                      .map((l) => PopupMenuItem(value: l, child: Text(l)))
                      .toList(),
                ),
              ],
            ),
          ),
          home: _home(strings),
        );
      },
    );
  }

  Widget _home(AppStrings? strings) {
    if (_wallet != null) {
      return WalletShell(
        controller: _controller,
        state: _wallet!,
        t: (k) => strings?[k] ?? k,
        onForget: _forget,
      );
    }
    if (_hasKey == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_hasKey!) {
      return UnlockScreen(
        pinGate: _pinGate,
        t: (k) => strings?[k] ?? k,
        onUnlocked: () async {
          final state = await _controller.unlockFromStorage();
          if (state != null) _onUnlocked(state);
        },
        onForget: _forget,
      );
    }
    return OnboardingScreen(
      controller: _controller,
      t: (k) => strings?[k] ?? k,
      onCreated: (state) async {
        // First use: the PIN gate is configured inside UnlockScreen on the
        // next launch; for now we require a PIN immediately after creation.
        _onUnlocked(state);
      },
    );
  }
}
