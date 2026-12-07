import 'dart:async';
import 'dart:math';

import 'package:url_launcher/url_launcher.dart';

import 'package:stellar_wallet_kit/src/adapters/freighter_adapter.dart'
    show CanLaunchUriFn, LaunchUriFn;
import 'package:stellar_wallet_kit/src/adapters/stellar_wallet_adapter.dart';
import 'package:stellar_wallet_kit/src/models/stellar_network.dart';

Future<bool> _defaultLaunchUri(
  Uri uri, {
  LaunchMode mode = LaunchMode.externalApplication,
}) {
  return launchUrl(uri, mode: mode);
}

/// Parsed response from an Albedo `public_key` intent callback.
class AlbedoPublicKeyResult {
  const AlbedoPublicKeyResult({
    required this.pubkey,
    this.signedMessage,
    this.signature,
  });

  final String pubkey;
  final String? signedMessage;
  final String? signature;
}

/// Parsed response from an Albedo `tx` intent callback.
class AlbedoTxResult {
  const AlbedoTxResult({
    required this.signedEnvelopeXdr,
    this.xdr,
    this.txHash,
    this.network,
    this.pubkey,
  });

  final String signedEnvelopeXdr;
  final String? xdr;
  final String? txHash;
  final String? network;
  final String? pubkey;
}

/// Adapter for Albedo (`https://albedo.link`) using its documented web intent
/// flow (`public_key` and `tx` intents) launched via `url_launcher`.
class AlbedoAdapter implements StellarWalletAdapter {
  AlbedoAdapter({
    this.baseUrl = 'https://albedo.link/confirm',
    this.callbackUrl,
    this.requireExisting = false,
    this.submit = false,
    this.awaitCallback = false,
    CanLaunchUriFn? canLaunchUri,
    LaunchUriFn? launchUri,
    Random? random,
  })  : _canLaunchUri = canLaunchUri ?? canLaunchUrl,
        _launchUri = launchUri ?? _defaultLaunchUri,
        _random = random ?? Random.secure();

  /// Albedo confirmation endpoint (`https://albedo.link/confirm`).
  final String baseUrl;

  /// Optional callback URL where Albedo POSTs intent results.
  /// Per Albedo's SEP-0007 callback dispatcher, URLs are prefixed with `url:`.
  final String? callbackUrl;

  /// Restricts `public_key` intent to existing Albedo accounts.
  final bool requireExisting;

  /// Whether Albedo should automatically submit signed `tx` intents to Horizon.
  final bool submit;

  /// When `true`, [connect] and [signTransaction] await [handleCallback] /
  /// [handleCallbackUri] before completing. When `false` (default), they return
  /// `null` immediately after launching the external browser.
  final bool awaitCallback;

  final CanLaunchUriFn _canLaunchUri;
  final LaunchUriFn _launchUri;
  final Random _random;

  String? _connectedPubkey;
  Completer<String?>? _pendingConnectCompleter;
  Completer<String?>? _pendingTxCompleter;

  @override
  String get id => 'albedo';

  @override
  String get displayName => 'Albedo';

  /// Public key received via the most recent `public_key` callback, if any.
  String? get connectedPubkey => _connectedPubkey;

  /// Builds an Albedo `public_key` intent URL with documented parameters:
  /// `intent=public_key`, `token`, optional `callback` (`url:...`), and
  /// optional `require_existing`.
  Uri buildPublicKeyUri({String? token}) {
    final effectiveToken = token ?? _generateToken();
    final queryParameters = <String, String>{
      'intent': 'public_key',
      'token': effectiveToken,
    };
    if (callbackUrl != null && callbackUrl!.isNotEmpty) {
      queryParameters['callback'] = _formatCallback(callbackUrl!);
    }
    if (requireExisting) {
      queryParameters['require_existing'] = 'true';
    }
    return Uri.parse(baseUrl).replace(queryParameters: queryParameters);
  }

  /// Builds an Albedo `tx` intent URL with documented parameters:
  /// `intent=tx`, `xdr`, `network`, optional `horizon` (for custom/futurenet),
  /// optional `pubkey`, optional `callback`, optional `description`, and
  /// optional `submit`.
  Uri buildTxUri({
    required String xdr,
    required StellarNetwork network,
    String? pubkey,
    String? description,
  }) {
    final queryParameters = <String, String>{
      'intent': 'tx',
      'xdr': xdr,
      'network': _networkParam(network),
    };
    if (network == StellarNetwork.futurenet) {
      queryParameters['horizon'] = 'https://horizon-futurenet.stellar.org';
    }
    final targetPubkey = pubkey ?? _connectedPubkey;
    if (targetPubkey != null && targetPubkey.isNotEmpty) {
      queryParameters['pubkey'] = targetPubkey;
    }
    if (callbackUrl != null && callbackUrl!.isNotEmpty) {
      queryParameters['callback'] = _formatCallback(callbackUrl!);
    }
    if (description != null && description.isNotEmpty) {
      queryParameters['description'] = description;
    }
    if (submit) {
      queryParameters['submit'] = 'true';
    }
    return Uri.parse(baseUrl).replace(queryParameters: queryParameters);
  }

  @override
  Future<String?> connect() async {
    final uri = buildPublicKeyUri();
    if (!awaitCallback) {
      await _launchIntentUri(uri);
      return null;
    }

    _pendingConnectCompleter?.complete(null);
    final completer = Completer<String?>();
    _pendingConnectCompleter = completer;
    try {
      await _launchIntentUri(uri);
    } catch (_) {
      if (identical(_pendingConnectCompleter, completer)) {
        _pendingConnectCompleter = null;
      }
      rethrow;
    }
    return completer.future;
  }

  @override
  Future<void> disconnect() async {
    _connectedPubkey = null;
    cancelPending();
  }

  @override
  Future<String?> signTransaction(String xdr, StellarNetwork network) async {
    final uri = buildTxUri(xdr: xdr, network: network);
    if (!awaitCallback) {
      await _launchIntentUri(uri);
      return null;
    }

    _pendingTxCompleter?.complete(null);
    final completer = Completer<String?>();
    _pendingTxCompleter = completer;
    try {
      await _launchIntentUri(uri);
    } catch (_) {
      if (identical(_pendingTxCompleter, completer)) {
        _pendingTxCompleter = null;
      }
      rethrow;
    }
    return completer.future;
  }

  /// Handles an Albedo callback URI (e.g. from a deep-link or redirect).
  /// Returns either [AlbedoPublicKeyResult], [AlbedoTxResult], or `null`.
  Object? handleCallbackUri(Uri uri) {
    final params = <String, dynamic>{...uri.queryParameters};
    if (params.isEmpty && uri.fragment.isNotEmpty) {
      params.addAll(Uri.splitQueryString(uri.fragment));
    }
    return handleCallback(params);
  }

  /// Handles a decoded Albedo callback payload map (`pubkey`, `signed_message`,
  /// `signature`, or `signed_envelope_xdr`, `tx_hash`, `xdr`, `network`).
  Object? handleCallback(Map<String, dynamic> payload) {
    final error = payload['error'];
    if (error != null) {
      final exception = StateError('Albedo intent error: $error');
      if (_pendingConnectCompleter != null &&
          !_pendingConnectCompleter!.isCompleted) {
        _pendingConnectCompleter!.completeError(exception);
      }
      if (_pendingTxCompleter != null && !_pendingTxCompleter!.isCompleted) {
        _pendingTxCompleter!.completeError(exception);
      }
      throw exception;
    }

    final signedEnvelopeXdr = payload['signed_envelope_xdr']?.toString();
    if (signedEnvelopeXdr != null && signedEnvelopeXdr.isNotEmpty) {
      final result = AlbedoTxResult(
        signedEnvelopeXdr: signedEnvelopeXdr,
        xdr: payload['xdr']?.toString(),
        txHash: payload['tx_hash']?.toString(),
        network: payload['network']?.toString(),
        pubkey: payload['pubkey']?.toString(),
      );
      if (_pendingTxCompleter != null && !_pendingTxCompleter!.isCompleted) {
        _pendingTxCompleter!.complete(signedEnvelopeXdr);
      }
      return result;
    }

    final pubkey = payload['pubkey']?.toString();
    if (pubkey != null && pubkey.isNotEmpty) {
      _connectedPubkey = pubkey;
      final result = AlbedoPublicKeyResult(
        pubkey: pubkey,
        signedMessage: payload['signed_message']?.toString(),
        signature: payload['signature']?.toString(),
      );
      if (_pendingConnectCompleter != null &&
          !_pendingConnectCompleter!.isCompleted) {
        _pendingConnectCompleter!.complete(pubkey);
      }
      return result;
    }

    return null;
  }

  /// Cancels any awaiting callback futures with `null`.
  void cancelPending() {
    if (_pendingConnectCompleter != null &&
        !_pendingConnectCompleter!.isCompleted) {
      _pendingConnectCompleter!.complete(null);
    }
    if (_pendingTxCompleter != null && !_pendingTxCompleter!.isCompleted) {
      _pendingTxCompleter!.complete(null);
    }
  }

  Future<void> _launchIntentUri(Uri uri) async {
    if (await _canLaunchUri(uri)) {
      final launched =
          await _launchUri(uri, mode: LaunchMode.externalApplication);
      if (launched) return;
    }
    throw StateError('Could not launch Albedo');
  }

  String _formatCallback(String rawCallback) {
    return rawCallback.startsWith('url:') ? rawCallback : 'url:$rawCallback';
  }

  String _networkParam(StellarNetwork network) {
    switch (network) {
      case StellarNetwork.mainnet:
        return 'public';
      case StellarNetwork.testnet:
        return 'testnet';
      case StellarNetwork.futurenet:
        return 'Test SDF Future Network ; October 2022';
    }
  }

  String _generateToken() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
