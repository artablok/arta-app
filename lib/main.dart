// Flutter 3.50 deprecates material in favor of material_ui; migrating the
// whole theme is out of scope for the crypto-core PR.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'core/crypto/provider.dart';
import 'core/crypto/secp256k1/provider_secp256k1.dart';

void main() {
  runApp(const ArtaApp());
}

final SigningProvider signingProvider = Secp256k1Provider();

class ArtaApp extends StatelessWidget {
  const ArtaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Arta Quantum',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFEA580C),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFAF7F1),
        fontFamily: 'Inter',
      ),
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Arta Quantum Wallet\nStage 1: crypto core ready.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
