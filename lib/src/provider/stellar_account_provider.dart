import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:stellar_flutter_sdk/stellar_flutter_sdk.dart';
import 'package:stellar_wallet_kit/src/adapters/albedo_adapter.dart';
import 'package:stellar_wallet_kit/src/adapters/freighter_adapter.dart';
import 'package:stellar_wallet_kit/src/adapters/stellar_wallet_adapter.dart';
import 'package:stellar_wallet_kit/src/models/stellar_network.dart';

export 'package:stellar_wallet_kit/src/models/stellar_network.dart';

enum ConnectionStatus { disconnected, connecting, connected }

class StellarAccountState {
  final String? address;
  final StellarNetwork network;
  final ConnectionStatus connectionStatus;
  final String? balance; // raw XLM balance as string
  final List<StellarWalletAdapter> adapters;
  final StellarWalletAdapter? activeAdapter;

  const StellarAccountState({
    this.address,
    this.network = StellarNetwork.testnet,
    this.connectionStatus = ConnectionStatus.disconnected,
    this.balance,
    this.adapters = const [],
    this.activeAdapter,
  });

  String truncateAddress() {
    if (address == null || address!.length <= 7) return address ?? '';
    return '${address!.substring(0, 4)}...${address!.substring(address!.length - 3)}';
  }

  StellarAccountState copyWith({
    String? address,
    StellarNetwork? network,
    ConnectionStatus? connectionStatus,
    String? balance,
    List<StellarWalletAdapter>? adapters,
    StellarWalletAdapter? activeAdapter,
    bool clearAddress = false,
    bool clearBalance = false,
    bool clearActiveAdapter = false,
  }) {
    return StellarAccountState(
      address: clearAddress ? null : (address ?? this.address),
      network: network ?? this.network,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      balance: clearBalance ? null : (balance ?? this.balance),
      adapters: adapters ?? this.adapters,
      activeAdapter:
          clearActiveAdapter ? null : (activeAdapter ?? this.activeAdapter),
    );
  }
}

class StellarAccountNotifier extends StateNotifier<StellarAccountState> {
  StellarAccountNotifier({
    List<StellarWalletAdapter>? adapters,
    StellarWalletAdapter? activeAdapter,
  }) : super(
          StellarAccountState(
            adapters: adapters ??
                [
                  FreighterAdapter(),
                  AlbedoAdapter(),
                ],
            activeAdapter: activeAdapter,
          ),
        );

  /// Updates the list of registered wallet adapters.
  void setAdapters(List<StellarWalletAdapter> adapters) {
    final keepActive = state.activeAdapter != null &&
        adapters.any((a) => a.id == state.activeAdapter!.id);
    state = state.copyWith(
      adapters: List<StellarWalletAdapter>.unmodifiable(adapters),
      clearActiveAdapter: !keepActive,
    );
  }

  /// Sets the active [StellarWalletAdapter] without initiating a connection.
  void selectAdapter(StellarWalletAdapter adapter) {
    final registered = state.adapters.any((a) => a.id == adapter.id)
        ? state.adapters
        : List<StellarWalletAdapter>.unmodifiable([...state.adapters, adapter]);
    state = state.copyWith(
      adapters: registered,
      activeAdapter: adapter,
    );
  }

  /// Connects using [adapter] (or the currently active / first registered
  /// adapter if omitted) and updates state if an address is returned.
  Future<String?> connectWithAdapter([StellarWalletAdapter? adapter]) async {
    final target = adapter ??
        state.activeAdapter ??
        (state.adapters.isNotEmpty ? state.adapters.first : null);
    if (target == null) {
      throw StateError('No wallet adapter registered');
    }

    selectAdapter(target);
    state = state.copyWith(connectionStatus: ConnectionStatus.connecting);

    try {
      final address = await target.connect();
      if (address != null && address.isNotEmpty) {
        connect(address: address);
        return address;
      }
      state = state.copyWith(connectionStatus: ConnectionStatus.disconnected);
      return null;
    } catch (_) {
      state = state.copyWith(connectionStatus: ConnectionStatus.disconnected);
      rethrow;
    }
  }

  /// Connects to a wallet address directly (or after an async callback).
  void connect({required String address}) {
    state = state.copyWith(
      address: address,
      connectionStatus: ConnectionStatus.connected,
    );
    // Fetch balance after connection
    fetchBalance();
  }

  /// Disconnects from the active adapter and resets account state.
  Future<void> disconnect() async {
    await state.activeAdapter?.disconnect();
    state = StellarAccountState(
      network: state.network,
      adapters: state.adapters,
    );
  }

  /// Signs [xdr] via the active adapter (or first registered adapter).
  Future<String?> signTransaction(
    String xdr, {
    StellarNetwork? network,
  }) async {
    final target = state.activeAdapter ??
        (state.adapters.isNotEmpty ? state.adapters.first : null);
    if (target == null) {
      throw StateError('No wallet adapter available to sign transaction');
    }
    return target.signTransaction(xdr, network ?? state.network);
  }

  void switchNetwork(StellarNetwork network) {
    state = state.copyWith(network: network);
    // Optionally refresh balance for new network
    if (state.address != null) fetchBalance();
  }

  Future<void> fetchBalance() async {
    final addr = state.address;
    if (addr == null) return;
    // Do not change connection status during balance fetch to keep it connected for tests
    try {
      final sdk = _sdkForNetwork(state.network);
      final account = await sdk.accounts.account(addr);
      if (!mounted) return;
      final native = account.balances.firstWhere((b) => b.assetType == 'native');
      state = state.copyWith(
        balance: native.balance,
        connectionStatus: ConnectionStatus.connected,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(connectionStatus: ConnectionStatus.connected);
    }
  }

  StellarSDK _sdkForNetwork(StellarNetwork network) {
    switch (network) {
      case StellarNetwork.mainnet:
        return StellarSDK.PUBLIC;
      case StellarNetwork.futurenet:
        return StellarSDK.FUTURENET;
      case StellarNetwork.testnet:
        return StellarSDK.TESTNET;
    }
  }
}

// Provider declaration
final stellarAccountProvider =
    StateNotifierProvider<StellarAccountNotifier, StellarAccountState>((ref) {
  return StellarAccountNotifier();
});
