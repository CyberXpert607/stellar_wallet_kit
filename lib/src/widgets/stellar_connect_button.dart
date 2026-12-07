import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:stellar_wallet_kit/stellar_wallet_kit.dart';

/// A button that initiates connection to a registered Stellar wallet adapter.
///
/// When more than one adapter is registered on [stellarAccountProvider],
/// tapping opens [StellarWalletSelector] so the user can pick a wallet.
/// Displays a truncated address when connected and disconnects on tap.
class StellarConnectButton extends ConsumerWidget {
  const StellarConnectButton({Key? key, this.style}) : super(key: key);

  final ButtonStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(stellarAccountProvider);
    final notifier = ref.read(stellarAccountProvider.notifier);
    final colorScheme = Theme.of(context).colorScheme;
    final isConnected = state.connectionStatus == ConnectionStatus.connected &&
        state.address != null;
    final isConnecting = state.connectionStatus == ConnectionStatus.connecting;

    return ElevatedButton(
      style: style,
      onPressed: isConnecting
          ? null
          : () async {
              if (isConnected) {
                await notifier.disconnect();
                return;
              }

              final adapters = state.adapters;
              StellarWalletAdapter? target;
              if (adapters.length > 1) {
                target = await StellarWalletSelector.show(
                  context,
                  adapters: adapters,
                  activeAdapter: state.activeAdapter,
                );
                if (target == null) return;
              } else if (adapters.length == 1) {
                target = adapters.first;
              } else {
                if (!context.mounted) return;
                final address = await _promptForAddress(context);
                if (address != null && address.isNotEmpty) {
                  notifier.connect(address: address);
                }
                return;
              }

              try {
                await notifier.connectWithAdapter(target);
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: colorScheme.errorContainer,
                    content: Text(
                      e.toString(),
                      style: TextStyle(color: colorScheme.onErrorContainer),
                    ),
                  ),
                );
              }
            },
      child: isConnecting
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : isConnected
              ? Text(_truncateAddress(state.address!))
              : Text(_disconnectedLabel(state.adapters)),
    );
  }

  String _disconnectedLabel(List<StellarWalletAdapter> adapters) {
    if (adapters.length == 1) {
      return 'Connect ${adapters.first.displayName}';
    }
    return 'Connect Wallet';
  }

  Future<String?> _promptForAddress(BuildContext context) async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Enter Stellar address'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'G...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(c).pop(controller.text),
            child: const Text('Connect'),
          ),
        ],
      ),
    );
  }

  String _truncateAddress(String address) {
    if (address.length <= 10) return address;
    return '${address.substring(0, 6)}…${address.substring(address.length - 4)}';
  }
}
