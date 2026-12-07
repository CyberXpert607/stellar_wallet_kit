import 'package:url_launcher/url_launcher.dart';

import 'package:stellar_wallet_kit/src/adapters/stellar_wallet_adapter.dart';
import 'package:stellar_wallet_kit/src/models/stellar_network.dart';

/// Signature for checking whether a URI can be launched.
typedef CanLaunchUriFn = Future<bool> Function(Uri uri);

/// Signature for launching a URI.
typedef LaunchUriFn = Future<bool> Function(Uri uri, {LaunchMode mode});

Future<bool> _defaultLaunchUri(Uri uri, {LaunchMode mode = LaunchMode.externalApplication}) {
  return launchUrl(uri, mode: mode);
}

/// Adapter handling Freighter deep-link integration (SEP-0007).
/// Builds a signing URL and launches it via `url_launcher`.
class FreighterAdapter implements StellarWalletAdapter {
  FreighterAdapter({
    this.callbackScheme = 'stellarwalletkit',
    CanLaunchUriFn? canLaunchUri,
    LaunchUriFn? launchUri,
  })  : _canLaunchUri = canLaunchUri ?? canLaunchUrl,
        _launchUri = launchUri ?? _defaultLaunchUri;

  final String callbackScheme;
  final CanLaunchUriFn _canLaunchUri;
  final LaunchUriFn _launchUri;

  @override
  String get id => 'freighter';

  @override
  String get displayName => 'Freighter';

  /// Build a SEP-0007 URL for a transaction XDR.
  /// [xdr] is the base64-encoded transaction XDR string.
  /// Returns the full URL to launch.
  String buildSignUrl({required String xdr, required String network}) {
    final uri = Uri(
      scheme: 'web+stellar',
      path: 'tx',
      queryParameters: {
        'xdr': xdr,
        'network': network,
        'callback': 'url:$callbackScheme://callback',
      },
    );
    return uri.toString();
  }

  /// Launch the signing flow.
  /// Returns true if the URL could be launched.
  Future<bool> launchSigning({required String signUrl}) async {
    final uri = Uri.parse(signUrl);
    if (await _canLaunchUri(uri)) {
      await _launchUri(uri, mode: LaunchMode.externalApplication);
      return true;
    }
    return false;
  }

  @override
  Future<String?> connect() async {
    // Freighter mobile/SEP-0007 relies on external deep-link callbacks rather
    // than a synchronous public-key intent.
    return null;
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<String?> signTransaction(String xdr, StellarNetwork network) async {
    final url = buildSignUrl(
      xdr: xdr,
      network: _networkString(network),
    );
    final launched = await launchSigning(signUrl: url);
    if (!launched) {
      throw StateError('Could not launch Freighter');
    }
    return null;
  }

  String _networkString(StellarNetwork net) {
    switch (net) {
      case StellarNetwork.mainnet:
        return 'Public';
      case StellarNetwork.testnet:
        return 'Testnet';
      case StellarNetwork.futurenet:
        return 'Futurenet';
    }
  }
}
