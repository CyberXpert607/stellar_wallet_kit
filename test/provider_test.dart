import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:stellar_wallet_kit/stellar_wallet_kit.dart';
import 'package:url_launcher/url_launcher.dart';

import 'mocks/mock_wallet_adapter.dart';

void main() {
  test('Initial state is disconnected with testnet', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final state = container.read(stellarAccountProvider);
    expect(state.connectionStatus, ConnectionStatus.disconnected);
    expect(state.network, StellarNetwork.testnet);
    expect(state.address, isNull);
    expect(state.balance, isNull);
    expect(state.activeAdapter, isNull);
    expect(state.adapters.map((a) => a.id), ['freighter', 'albedo']);
  });

  test('Connect updates address and status', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(stellarAccountProvider.notifier);
    notifier.connect(
      address: 'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWHF',
    );
    final state = container.read(stellarAccountProvider);
    expect(state.address, isNotNull);
    expect(state.connectionStatus, ConnectionStatus.connected);
    // Balance will be fetched asynchronously; we allow null here
  });

  test('Provider connects and signs via each adapter and switches adapters',
      () async {
    final adapterA = MockWalletAdapter(
      id: 'wallet_a',
      displayName: 'Wallet A',
      mockAddress: 'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWHF',
    );
    final adapterB = MockWalletAdapter(
      id: 'wallet_b',
      displayName: 'Wallet B',
      mockAddress: 'GBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB',
    );

    final container = ProviderContainer(
      overrides: [
        stellarAccountProvider.overrideWith(
          (ref) => StellarAccountNotifier(adapters: [adapterA, adapterB]),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(stellarAccountProvider.notifier);

    // Connect and sign via adapter A
    final addrA = await notifier.connectWithAdapter(adapterA);
    expect(addrA, adapterA.mockAddress);
    expect(container.read(stellarAccountProvider).activeAdapter?.id, 'wallet_a');
    expect(container.read(stellarAccountProvider).address, adapterA.mockAddress);
    expect(
      container.read(stellarAccountProvider).connectionStatus,
      ConnectionStatus.connected,
    );
    expect(adapterA.connectCalls, 1);

    final signedA = await notifier.signTransaction(
      'XDR_A',
      network: StellarNetwork.testnet,
    );
    expect(signedA, 'signed_wallet_a_XDR_A');
    expect(adapterA.signedRequests, [
      const MockSignedRequest('XDR_A', StellarNetwork.testnet),
    ]);

    // Disconnect adapter A and switch to adapter B
    await notifier.disconnect();
    expect(adapterA.disconnectCalls, 1);
    expect(container.read(stellarAccountProvider).address, isNull);
    expect(container.read(stellarAccountProvider).activeAdapter, isNull);
    expect(
      container.read(stellarAccountProvider).connectionStatus,
      ConnectionStatus.disconnected,
    );

    final addrB = await notifier.connectWithAdapter(adapterB);
    expect(addrB, adapterB.mockAddress);
    expect(container.read(stellarAccountProvider).activeAdapter?.id, 'wallet_b');
    expect(container.read(stellarAccountProvider).address, adapterB.mockAddress);
    expect(adapterB.connectCalls, 1);

    notifier.switchNetwork(StellarNetwork.mainnet);
    final signedB = await notifier.signTransaction('XDR_B');
    expect(signedB, 'signed_wallet_b_XDR_B');
    expect(adapterB.signedRequests, [
      const MockSignedRequest('XDR_B', StellarNetwork.mainnet),
    ]);
  });

  test('Provider routes signTransaction through FreighterAdapter', () async {
    final launchedUris = <Uri>[];
    final freighter = FreighterAdapter(
      callbackScheme: 'myapp',
      canLaunchUri: (_) async => true,
      launchUri: (uri, {LaunchMode mode = LaunchMode.externalApplication}) async {
        launchedUris.add(uri);
        return true;
      },
    );

    final container = ProviderContainer(
      overrides: [
        stellarAccountProvider.overrideWith(
          (ref) => StellarAccountNotifier(adapters: [freighter]),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(stellarAccountProvider.notifier);
    final connectResult = await notifier.connectWithAdapter(freighter);
    expect(connectResult, isNull);
    expect(container.read(stellarAccountProvider).activeAdapter?.id, 'freighter');

    final signResult = await notifier.signTransaction(
      'AAAA_TEST_XDR',
      network: StellarNetwork.mainnet,
    );
    expect(signResult, isNull);
    expect(launchedUris, hasLength(1));
    final uri = launchedUris.single;
    expect(uri.scheme, 'web+stellar');
    expect(uri.path, 'tx');
    expect(uri.queryParameters['xdr'], 'AAAA_TEST_XDR');
    expect(uri.queryParameters['network'], 'Public');
    expect(uri.queryParameters['callback'], 'url:myapp://callback');
  });

  test(
      'Provider connects and signs via AlbedoAdapter with documented intent parameters and callbacks',
      () async {
    final launchedUris = <Uri>[];
    late AlbedoAdapter albedo;
    albedo = AlbedoAdapter(
      callbackUrl: 'https://dapp.example/albedo-callback',
      requireExisting: true,
      awaitCallback: true,
      canLaunchUri: (_) async => true,
      launchUri: (uri, {LaunchMode mode = LaunchMode.externalApplication}) async {
        launchedUris.add(uri);
        final intent = uri.queryParameters['intent'];
        scheduleMicrotask(() {
          if (intent == 'public_key') {
            albedo.handleCallback({
              'pubkey': 'GCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC',
              'signed_message': 'deadbeef',
              'signature': 'cafebabe',
            });
          } else if (intent == 'tx') {
            albedo.handleCallbackUri(
              Uri.parse(
                'https://dapp.example/albedo-callback'
                '?signed_envelope_xdr=SIGNED_ALBEDO_XDR'
                '&tx_hash=abc123'
                '&network=testnet',
              ),
            );
          }
        });
        return true;
      },
    );

    final container = ProviderContainer(
      overrides: [
        stellarAccountProvider.overrideWith(
          (ref) => StellarAccountNotifier(adapters: [albedo]),
        ),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(stellarAccountProvider.notifier);
    final pubkey = await notifier.connectWithAdapter(albedo);
    expect(
      pubkey,
      'GCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC',
    );
    expect(container.read(stellarAccountProvider).address, pubkey);
    expect(container.read(stellarAccountProvider).activeAdapter?.id, 'albedo');

    final connectUri = launchedUris.first;
    expect(connectUri.scheme, 'https');
    expect(connectUri.host, 'albedo.link');
    expect(connectUri.path, '/confirm');
    expect(connectUri.queryParameters['intent'], 'public_key');
    expect(connectUri.queryParameters['token'], isNotEmpty);
    expect(
      connectUri.queryParameters['callback'],
      'url:https://dapp.example/albedo-callback',
    );
    expect(connectUri.queryParameters['require_existing'], 'true');

    final signedXdr = await notifier.signTransaction(
      'UNSIGNED_XDR',
      network: StellarNetwork.testnet,
    );
    expect(signedXdr, 'SIGNED_ALBEDO_XDR');

    final txUri = launchedUris[1];
    expect(txUri.queryParameters['intent'], 'tx');
    expect(txUri.queryParameters['xdr'], 'UNSIGNED_XDR');
    expect(txUri.queryParameters['network'], 'testnet');
    expect(txUri.queryParameters['pubkey'], pubkey);
    expect(
      txUri.queryParameters['callback'],
      'url:https://dapp.example/albedo-callback',
    );
  });

  test('AlbedoAdapter maps futurenet to passphrase and horizon URL', () {
    final albedo = AlbedoAdapter(submit: true);
    final uri = albedo.buildTxUri(
      xdr: 'XDR_FUT',
      network: StellarNetwork.futurenet,
      description: 'Test futurenet tx',
    );
    expect(
      uri.queryParameters['network'],
      'Test SDF Future Network ; October 2022',
    );
    expect(
      uri.queryParameters['horizon'],
      'https://horizon-futurenet.stellar.org',
    );
    expect(uri.queryParameters['description'], 'Test futurenet tx');
    expect(uri.queryParameters['submit'], 'true');
  });
}
