import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:stellar_wallet_kit/stellar_wallet_kit.dart';

/// Bottom sheet that shows transaction details and triggers signing via the
/// active [StellarWalletAdapter] from [stellarAccountProvider] (or an optional
/// explicit [adapter]).
class StellarSignRequestSheet extends StatelessWidget {
  const StellarSignRequestSheet({
    Key? key,
    required this.transactionXdr,
    this.memo,
    this.network = StellarNetwork.testnet,
    this.adapter,
  }) : super(key: key);

  final String transactionXdr;
  final String? memo;
  final StellarNetwork network;
  final StellarWalletAdapter? adapter;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final resolvedAdapter = _resolveAdapter(context);

    return Padding(
      padding: MediaQuery.of(context).viewInsets,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            leading: Icon(Icons.payment),
            title: Text('Sign Transaction'),
          ),
          if (memo != null) ListTile(title: Text('Memo: $memo')),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () async {
              try {
                final container = _maybeContainer(context);
                if (adapter == null && container != null) {
                  await container
                      .read(stellarAccountProvider.notifier)
                      .signTransaction(transactionXdr, network: network);
                } else {
                  await resolvedAdapter.signTransaction(
                    transactionXdr,
                    network,
                  );
                }
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: colorScheme.errorContainer,
                    content: Text(
                      'Could not launch ${resolvedAdapter.displayName}',
                      style: TextStyle(color: colorScheme.onErrorContainer),
                    ),
                  ),
                );
              }
            },
            child: Text('Open ${resolvedAdapter.displayName} to Sign'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  ProviderContainer? _maybeContainer(BuildContext context) {
    try {
      return ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  StellarWalletAdapter _resolveAdapter(BuildContext context) {
    if (adapter != null) return adapter!;
    final container = _maybeContainer(context);
    if (container != null) {
      final state = container.read(stellarAccountProvider);
      if (state.activeAdapter != null) return state.activeAdapter!;
      if (state.adapters.isNotEmpty) return state.adapters.first;
    }
    return FreighterAdapter();
  }
}
