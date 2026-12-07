import 'package:flutter/material.dart';
import 'package:stellar_wallet_kit/src/adapters/stellar_wallet_adapter.dart';

/// Material 3 bottom sheet listing the registered [StellarWalletAdapter]s so
/// the user can choose which wallet to connect.
class StellarWalletSelector extends StatelessWidget {
  const StellarWalletSelector({
    Key? key,
    required this.adapters,
    this.activeAdapter,
    this.onSelected,
  }) : super(key: key);

  final List<StellarWalletAdapter> adapters;
  final StellarWalletAdapter? activeAdapter;
  final ValueChanged<StellarWalletAdapter>? onSelected;

  /// Presents [StellarWalletSelector] in a Material 3 modal bottom sheet and
  /// resolves with the chosen [StellarWalletAdapter], or `null` if dismissed.
  static Future<StellarWalletAdapter?> show(
    BuildContext context, {
    required List<StellarWalletAdapter> adapters,
    StellarWalletAdapter? activeAdapter,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<StellarWalletAdapter>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: colorScheme.surface,
      builder: (sheetContext) => StellarWalletSelector(
        adapters: adapters,
        activeAdapter: activeAdapter,
        onSelected: (adapter) => Navigator.of(sheetContext).pop(adapter),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Text(
              'Select Wallet',
              style: textTheme.titleLarge?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 4),
          if (adapters.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No wallet adapters registered.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: adapters.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                color: colorScheme.outlineVariant,
              ),
              itemBuilder: (context, index) {
                final adapter = adapters[index];
                final isSelected = activeAdapter?.id == adapter.id;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: CircleAvatar(
                    backgroundColor: isSelected
                        ? colorScheme.primaryContainer
                        : colorScheme.secondaryContainer,
                    foregroundColor: isSelected
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSecondaryContainer,
                    child: const Icon(Icons.account_balance_wallet_outlined),
                  ),
                  title: Text(
                    adapter.displayName,
                    style: textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    adapter.id,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(Icons.check_circle, color: colorScheme.primary)
                      : Icon(
                          Icons.chevron_right,
                          color: colorScheme.onSurfaceVariant,
                        ),
                  onTap: () {
                    if (onSelected != null) {
                      onSelected!(adapter);
                    } else {
                      Navigator.of(context).pop(adapter);
                    }
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}
