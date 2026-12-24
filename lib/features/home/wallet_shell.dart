library;

// Flutter 3.50 deprecates material in favor of material_ui; migration is
// out of scope for stage 1.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/crypto/secp256k1/provider_secp256k1.dart';
import '../../core/network/lcd_client.dart';
import '../../core/network/models.dart';
import '../../core/network/tx_signer.dart';
import '../onboarding/wallet_controller.dart';
import '../wallet/amount_format.dart';
import '../wallet/wallet_service.dart';
import 'home_screen.dart';

/// Root for an unlocked wallet: builds WalletService, loads on-chain state,
/// wires the four actions to the signer stack.
class WalletShell extends StatefulWidget {
  final WalletController controller;
  final WalletState state;
  final String Function(String key) t;
  final VoidCallback onForget;

  const WalletShell({
    super.key,
    required this.controller,
    required this.state,
    required this.t,
    required this.onForget,
  });

  @override
  State<WalletShell> createState() => _WalletShellState();
}

class _WalletShellState extends State<WalletShell> {
  late final WalletService _service;
  Balances? _balances;
  List<DelegationInfo> _delegations = const [];
  List<RewardInfo> _rewards = const [];
  List<ValidatorInfo> _validators = const [];
  String? _status;
  bool _busy = false;
  int _refCount = 0;

  @override
  void initState() {
    super.initState();
    final provider = Secp256k1Provider();
    _service = WalletService(
      lcd: LcdClient(baseUrl: 'https://api.artaquantum.com'),
      signer: TxSigner(provider),
      provider: provider,
    );
    refresh();
  }

  Future<void> refresh() async {
    final addr = widget.state.account.address;
    try {
      final results = await Future.wait([
        _service.balances(addr),
        _service.lcd.getValidators(),
        _service.lcd.getDelegations(addr),
        _service.lcd.getRewards(addr),
        _service.lcd.faucetRefs(addr),
      ]);
      setState(() {
        _balances = results[0] as Balances;
        _validators = results[1] as List<ValidatorInfo>;
        _delegations = results[2] as List<DelegationInfo>;
        _rewards = results[3] as List<RewardInfo>;
        _refCount = results[4] as int;
      });
    } catch (e) {
      setState(() => _status = e.toString());
    }
  }

  Future<void> _run(Future<String> Function() action, String doing) async {
    setState(() {
      _busy = true;
      _status = doing;
    });
    try {
      final hash = await action();
      setState(() => _status = 'tx: $hash');
      await _service.confirmIncluded(hash);
      await refresh();
      setState(() => _status = 'included: $hash');
    } catch (e) {
      setState(() => _status = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _faucet() async {
    setState(() => _busy = true);
    try {
      final res = await _service.lcd
          .faucetClaim(widget.state.account.address, ref: null);
      setState(
          () => _status = widget.t('faucetDone').replaceAll('{result}', res));
      await Future<void>.delayed(const Duration(seconds: 5));
      await refresh();
    } catch (e) {
      setState(() => _status = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return HomeScreen(
      t: widget.t,
      address: widget.state.account.address,
      balances: _balances,
      validators: _validators,
      delegations: _delegations,
      rewards: _rewards,
      refCount: _refCount,
      busy: _busy,
      status: _status,
      onRefresh: refresh,
      onFaucet: _faucet,
      onSend: (to, amountArt) => _run(
        () => _service.send(
          account: widget.state.account,
          to: to,
          amountBase: artToBase(amountArt).toString(),
        ),
        'sending...',
      ),
      onStake: (validator, amountArt) => _run(
        () => _service.delegate(
          account: widget.state.account,
          validator: validator,
          amountBase: artToBase(amountArt).toString(),
        ),
        'staking...',
      ),
      onCollect: () => _run(
        () => _service.collectRewards(
            account: widget.state.account, rewards: _rewards),
        'collecting...',
      ),
      onForget: widget.onForget,
    );
  }
}
