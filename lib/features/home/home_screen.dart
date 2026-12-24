library;

// Flutter 3.50 deprecates material in favor of material_ui; migration is
// out of scope for stage 1.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/network/models.dart';
import '../wallet/amount_format.dart';
import '../wallet/wallet_service.dart';

/// Unlocked wallet home: big "Your ART", Available / Earning / Earned cards,
/// four actions (faucet, stake, collect, send), referral block.
class HomeScreen extends StatefulWidget {
  final String Function(String key) t;
  final String address;
  final Balances? balances;
  final List<ValidatorInfo> validators;
  final List<DelegationInfo> delegations;
  final List<RewardInfo> rewards;
  final int refCount;
  final bool busy;
  final String? status;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onFaucet;
  final Future<void> Function(String to, String amountArt) onSend;
  final Future<void> Function(String validator, String amountArt) onStake;
  final Future<void> Function() onCollect;
  final VoidCallback onForget;

  const HomeScreen({
    super.key,
    required this.t,
    required this.address,
    required this.balances,
    required this.validators,
    required this.delegations,
    required this.rewards,
    required this.refCount,
    required this.busy,
    required this.status,
    required this.onRefresh,
    required this.onFaucet,
    required this.onSend,
    required this.onStake,
    required this.onCollect,
    required this.onForget,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showSend = false;
  bool _showStake = false;
  final _sendTo = TextEditingController();
  final _sendAmount = TextEditingController();
  final _stakeAmount = TextEditingController();
  String? _stakeValidator;

  String _fmt(String key, Map<String, String> params) {
    var s = widget.t(key);
    params.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final b = widget.balances;
    _stakeValidator ??= widget.validators.isNotEmpty
        ? widget.validators.first.operatorAddress
        : null;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: widget.onRefresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                Center(
                  child: Column(
                    children: [
                      Text(t('yourArt'),
                          style: const TextStyle(color: Colors.black54)),
                      const SizedBox(height: 4),
                      Text(
                        b == null ? '—' : baseToArt(b.total),
                        style: const TextStyle(
                            fontSize: 44, fontWeight: FontWeight.w800),
                      ),
                      Text(b == null ? '' : 'ART',
                          style: const TextStyle(color: Colors.black38)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _statCard(
                        t('available'), b == null ? '—' : baseToArt(b.liquid)),
                    _statCard(
                        t('earning'), b == null ? '—' : baseToArt(b.staked)),
                    _statCard(
                        t('earned'), b == null ? '—' : baseToArt(b.rewards)),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton(
                        onPressed: widget.busy ? null : widget.onFaucet,
                        child: Text(t('getFree'))),
                    FilledButton(
                      onPressed: widget.busy
                          ? null
                          : () => setState(() => _showStake = !_showStake),
                      child: Text(t('earn')),
                    ),
                    FilledButton(
                      onPressed: widget.busy ? null : widget.onCollect,
                      child: Text(t('collect')),
                    ),
                    FilledButton(
                      onPressed: widget.busy
                          ? null
                          : () => setState(() => _showSend = !_showSend),
                      child: Text(t('send')),
                    ),
                  ],
                ),
                if (_showSend) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(t('sendTitle'),
                              style: Theme.of(context).textTheme.titleMedium),
                          TextField(
                            controller: _sendTo,
                            decoration:
                                const InputDecoration(hintText: 'arta1…'),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _sendAmount,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(hintText: 'ART'),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  if (b != null) {
                                    final max = b.liquid - BigInt.from(50000);
                                    _sendAmount.text = baseToArt(
                                        max < BigInt.zero ? BigInt.zero : max);
                                  }
                                },
                                child: Text(t('maxBtn')),
                              ),
                            ],
                          ),
                          Text(t('feeBufferHint'),
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.black45)),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: widget.busy
                                ? null
                                : () {
                                    widget.onSend(_sendTo.text.trim(),
                                        _sendAmount.text.trim());
                                  },
                            child: Text(t('sendGo')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (_showStake) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(t('stakeTitle'),
                              style: Theme.of(context).textTheme.titleMedium),
                          DropdownButtonFormField<String>(
                            // ignore: deprecated_member_use
                            value: _stakeValidator,
                            items: [
                              for (final v in widget.validators)
                                DropdownMenuItem(
                                  value: v.operatorAddress,
                                  child: Text(v.moniker,
                                      overflow: TextOverflow.ellipsis),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => _stakeValidator = v),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _stakeAmount,
                                  keyboardType: TextInputType.number,
                                  decoration:
                                      const InputDecoration(hintText: 'ART'),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  if (b != null) {
                                    final max = b.liquid - BigInt.from(50000);
                                    _stakeAmount.text = baseToArt(
                                        max < BigInt.zero ? BigInt.zero : max);
                                  }
                                },
                                child: Text(t('maxBtn')),
                              ),
                            ],
                          ),
                          Text(t('feeBufferHint'),
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.black45)),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: widget.busy
                                ? null
                                : () {
                                    final v = _stakeValidator;
                                    if (v != null) {
                                      widget.onStake(
                                          v, _stakeAmount.text.trim());
                                    }
                                  },
                            child: Text(t('stakeGo')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(t('invite'),
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        SelectableText(
                          'https://artaquantum.com/?ref=${widget.address}',
                          style: const TextStyle(
                              fontFamily: 'monospace', fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(_fmt('invited', {
                          'n': '${widget.refCount}',
                          'art': '${widget.refCount * 2}'
                        })),
                        Text(t('refNote'),
                            style: const TextStyle(
                                fontSize: 12, color: Colors.black45)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText(widget.address,
                    style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: Colors.black38)),
                if (widget.status != null) ...[
                  const SizedBox(height: 8),
                  Text(widget.status!, style: const TextStyle(fontSize: 12)),
                ],
                const SizedBox(height: 12),
                TextButton(
                  onPressed: widget.onForget,
                  child: Text(t('forgetKey'),
                      style: const TextStyle(color: Colors.black38)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statCard(String label, String value) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Text(label,
                  style: const TextStyle(fontSize: 11, color: Colors.black45)),
              const SizedBox(height: 4),
              Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13),
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}
