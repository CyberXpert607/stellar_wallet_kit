import 'package:stellar_wallet_kit/src/models/stellar_network.dart';

/// Abstract interface that every Stellar wallet integration must implement.
abstract class StellarWalletAdapter {
  /// Stable unique identifier for this adapter (e.g. `'freighter'`, `'albedo'`).
  String get id;

  /// Human-readable wallet name displayed in UI selectors.
  String get displayName;

  /// Initiates a wallet connection and returns the connected public key,
  /// or `null` if the flow completes asynchronously via an external callback
  /// or was cancelled.
  Future<String?> connect();

  /// Ends the active wallet session and clears adapter-local state.
  Future<void> disconnect();

  /// Requests signing of a base64-encoded transaction [xdr] on [network].
  ///
  /// Returns the signed transaction XDR if available synchronously from the
  /// wallet response, or `null` when signing is dispatched externally (such as
  /// via SEP-0007 deep link) and fulfilled asynchronously.
  Future<String?> signTransaction(String xdr, StellarNetwork network);
}
