import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:stellar_wallet_kit/stellar_wallet_kit.dart';

import 'mocks/mock_wallet_adapter.dart';

void main() {
  group('StellarAddressChip', () {
    testWidgets('displays truncated address when provided', (tester) async {
      final container = ProviderContainer(overrides: [
        stellarAccountProvider.overrideWith((ref) {
          final notifier = StellarAccountNotifier();
          notifier.connect(
            address: 'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWHF',
          );
          return notifier;
        }),
      ]);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: StellarAddressChip())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('GAAAAA…WHF'), findsOneWidget);
    });
  });

  group('StellarBalanceDisplay', () {
    testWidgets('shows balance when available', (tester) async {
      final container = ProviderContainer(overrides: [
        stellarAccountProvider.overrideWith((ref) {
          final notifier = StellarAccountNotifier();
          // manually set state with balance
          notifier.state = notifier.state.copyWith(
            address: 'GTEST',
            balance: '100.0',
            connectionStatus: ConnectionStatus.connected,
          );
          return notifier;
        }),
      ]);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child:
              const MaterialApp(home: Scaffold(body: StellarBalanceDisplay())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Balance: 100.0 XLM'), findsOneWidget);
    });
  });

  group('StellarNetworkSwitcher', () {
    testWidgets('shows dropdown with current network', (tester) async {
      final container = ProviderContainer(overrides: [
        stellarAccountProvider.overrideWith((ref) {
          final notifier = StellarAccountNotifier();
          notifier.state =
              notifier.state.copyWith(network: StellarNetwork.futurenet);
          return notifier;
        }),
      ]);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child:
              const MaterialApp(home: Scaffold(body: StellarNetworkSwitcher())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Futurenet'), findsOneWidget);
    });
  });

  group('StellarSignRequestSheet', () {
    testWidgets('renders without crashing', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StellarSignRequestSheet(
              transactionXdr: 'AAAABBBB',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sign Transaction'), findsOneWidget);
    });

    testWidgets('routes signing through active provider adapter',
        (tester) async {
      final adapter = MockWalletAdapter(
        id: 'albedo',
        displayName: 'Albedo',
      );
      final container = ProviderContainer(overrides: [
        stellarAccountProvider.overrideWith(
          (ref) => StellarAccountNotifier(
            adapters: [adapter],
            activeAdapter: adapter,
          ),
        ),
      ]);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: StellarSignRequestSheet(
                transactionXdr: 'SIGN_ME_XDR',
                network: StellarNetwork.mainnet,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Albedo to Sign'));
      await tester.pumpAndSettle();

      expect(adapter.signedRequests, [
        const MockSignedRequest('SIGN_ME_XDR', StellarNetwork.mainnet),
      ]);
    });
  });

  group('StellarWalletSelector & StellarConnectButton', () {
    testWidgets('selector lists registered adapters and notifies selection',
        (tester) async {
      final freighter = MockWalletAdapter(
        id: 'freighter',
        displayName: 'Freighter',
      );
      final albedo = MockWalletAdapter(
        id: 'albedo',
        displayName: 'Albedo',
      );
      StellarWalletAdapter? selected;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: Scaffold(
            body: StellarWalletSelector(
              adapters: [freighter, albedo],
              activeAdapter: freighter,
              onSelected: (adapter) => selected = adapter,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Select Wallet'), findsOneWidget);
      expect(find.text('Freighter'), findsOneWidget);
      expect(find.text('Albedo'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);

      await tester.tap(find.text('Albedo'));
      await tester.pumpAndSettle();

      expect(selected, same(albedo));
    });

    testWidgets(
        'connect button opens selector for multiple adapters and connects selected',
        (tester) async {
      final freighter = MockWalletAdapter(
        id: 'freighter',
        displayName: 'Freighter',
        mockAddress:
            'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAWHF',
      );
      final albedo = MockWalletAdapter(
        id: 'albedo',
        displayName: 'Albedo',
        mockAddress:
            'GBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB',
      );
      final container = ProviderContainer(overrides: [
        stellarAccountProvider.overrideWith(
          (ref) => StellarAccountNotifier(adapters: [freighter, albedo]),
        ),
      ]);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData(useMaterial3: true),
            home: const Scaffold(body: StellarConnectButton()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connect Wallet'), findsOneWidget);

      await tester.tap(find.text('Connect Wallet'));
      await tester.pumpAndSettle();

      // Bottom sheet opened with both adapters
      expect(find.text('Select Wallet'), findsOneWidget);
      expect(find.text('Freighter'), findsOneWidget);
      expect(find.text('Albedo'), findsOneWidget);

      // Selecting Albedo connects through AlbedoAdapter
      await tester.tap(find.text('Albedo'));
      await tester.pumpAndSettle();

      expect(albedo.connectCalls, 1);
      expect(freighter.connectCalls, 0);
      final state = container.read(stellarAccountProvider);
      expect(state.activeAdapter, same(albedo));
      expect(state.address, albedo.mockAddress);
      expect(state.connectionStatus, ConnectionStatus.connected);
      expect(find.text('GBBBBB…BBBB'), findsOneWidget);
    });

    testWidgets(
        'connect button skips selector when only one adapter is registered',
        (tester) async {
      final single = MockWalletAdapter(
        id: 'albedo',
        displayName: 'Albedo',
        mockAddress:
            'GCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC',
      );
      final container = ProviderContainer(overrides: [
        stellarAccountProvider.overrideWith(
          (ref) => StellarAccountNotifier(adapters: [single]),
        ),
      ]);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData(useMaterial3: true),
            home: const Scaffold(body: StellarConnectButton()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connect Albedo'), findsOneWidget);

      await tester.tap(find.text('Connect Albedo'));
      await tester.pumpAndSettle();

      expect(find.text('Select Wallet'), findsNothing);
      expect(single.connectCalls, 1);
      expect(container.read(stellarAccountProvider).address, single.mockAddress);
    });
  });
}
