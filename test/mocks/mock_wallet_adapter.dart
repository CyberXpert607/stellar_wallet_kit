import 'package:stellar_wallet_kit/stellar_wallet_kit.dart';

/// Recorded signing call captured by [MockWalletAdapter].
class MockSignedRequest {
  const MockSignedRequest(this.xdr, this.network);

  final String xdr;
  final StellarNetwork network;

  @override
  bool operator ==(Object other) =>
      other is MockSignedRequest &&
      other.xdr == xdr &&
      other.network == network;

  @override
  int get hashCode => Object.hash(xdr, network);
}

/// Test double implementing [StellarWalletAdapter] for unit and widget tests.
class MockWalletAdapter implements StellarWalletAdapter {
  MockWalletAdapter({
    this.id = 'mock',
    this.displayName = 'Mock Wallet',
    this.mockAddress =
        'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWHF',
    this.shouldThrowOnConnect = false,
    this.shouldThrowOnSign = false,
  });

  @override
  final String id;

  @override
  final String displayName;

  final String? mockAddress;
  final bool shouldThrowOnConnect;
  final bool shouldThrowOnSign;

  int connectCalls = 0;
  int disconnectCalls = 0;
  final List<MockSignedRequest> signedRequests = [];

  @override
  Future<String?> connect() async {
    connectCalls++;
    if (shouldThrowOnConnect) {
      throw StateError('Mock connect failure for $id');
    }
    return mockAddress;
  }

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
  }

  @override
  Future<String?> signTransaction(String xdr, StellarNetwork network) async {
    signedRequests.add(MockSignedRequest(xdr, network));
    if (shouldThrowOnSign) {
      throw StateError('Mock sign failure for $id');
    }
    return 'signed_${id}_$xdr';
  }
}
