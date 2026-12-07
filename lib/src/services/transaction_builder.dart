import 'package:stellar_flutter_sdk/stellar_flutter_sdk.dart';
import 'package:stellar_wallet_kit/src/models/stellar_network.dart';

/// Builds a real Stellar payment transaction for the example app.
class TransactionBuilderService {
  /// Build a payment transaction from source account to destination.
  ///
  /// [sourceSecret] - Secret key of the source account (must be funded on the target network)
  /// [destinationAddress] - Public key of the destination account
  /// [amount] - Amount in XLM to send (e.g., "1.5")
  /// [memoText] - Optional memo text
  /// [network] - Stellar network (`testnet`, `mainnet`, or `futurenet`)
  ///
  /// Returns a signed transaction XDR as a base64 string.
  static Future<String> buildPaymentTransaction({
    required String sourceSecret,
    required String destinationAddress,
    required String amount,
    String? memoText,
    StellarNetwork network = StellarNetwork.testnet,
  }) async {
    final sourceKeypair = KeyPair.fromSecretSeed(sourceSecret);
    final sourceAddress = sourceKeypair.accountId;

    final sdk = _sdkForNetwork(network);
    final sdkNetwork = _networkFor(network);

    final accountResponse = await sdk.accounts.account(sourceAddress);
    final sourceAccount = Account(
      accountResponse.accountId,
      accountResponse.sequenceNumber,
    );

    final paymentOperation = PaymentOperationBuilder(
      destinationAddress,
      Asset.NATIVE,
      amount,
    ).build();

    final deadline = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 30;
    final transaction = TransactionBuilder(sourceAccount)
      ..addOperation(paymentOperation)
      ..setMaxOperationFee(AbstractTransaction.MIN_BASE_FEE)
      ..addPreconditions(
        TransactionPreconditions()..timeBounds = TimeBounds(0, deadline),
      );

    if (memoText != null && memoText.isNotEmpty) {
      transaction.addMemo(MemoText(memoText));
    }

    final builtTransaction = transaction.build();
    builtTransaction.sign(sourceKeypair, sdkNetwork);

    return builtTransaction.toEnvelopeXdrBase64();
  }

  static StellarSDK _sdkForNetwork(StellarNetwork network) {
    switch (network) {
      case StellarNetwork.mainnet:
        return StellarSDK.PUBLIC;
      case StellarNetwork.futurenet:
        return StellarSDK.FUTURENET;
      case StellarNetwork.testnet:
        return StellarSDK.TESTNET;
    }
  }

  static Network _networkFor(StellarNetwork network) {
    switch (network) {
      case StellarNetwork.mainnet:
        return Network.PUBLIC;
      case StellarNetwork.futurenet:
        return Network.FUTURENET;
      case StellarNetwork.testnet:
        return Network.TESTNET;
    }
  }
}
