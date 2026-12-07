# stellar_wallet_kit

A Flutter package that provides a drop‑in multi-wallet integration toolkit for Stellar dApps.

## Features
- Riverpod (`hooks_riverpod`) state management (`stellarAccountProvider` / `StellarAccountNotifier`).
- Pluggable `StellarWalletAdapter` architecture with built-in adapters:
  - `FreighterAdapter` (SEP-0007 deep-link signing)
  - `AlbedoAdapter` (Albedo web intent flow for `public_key` and `tx` with callback handling)
- Material 3 wallet selector bottom sheet (`StellarWalletSelector`) triggered automatically by `StellarConnectButton` when multiple adapters are registered.
- Ready‑to‑use widgets:
  - `StellarConnectButton`
  - `StellarWalletSelector`
  - `StellarAddressChip`
  - `StellarBalanceDisplay`
  - `StellarNetworkSwitcher`
  - `StellarSignRequestSheet`
- Example app demonstrating a full flow: **Connect → Balance → Sign/Pay**.
- CI workflow (GitHub Actions) that runs `flutter test` on every push/PR.

## Supported Wallets

| Wallet | Status | Adapter / Mechanism |
| --- | --- | --- |
| Freighter | Supported | `FreighterAdapter` (`web+stellar:` SEP-0007 deep-link signing) |
| Albedo | Supported | `AlbedoAdapter` (`https://albedo.link/confirm` `public_key` & `tx` intents) |
| xBull | Planned | — |

## Installation (local development)
Add a path dependency in your app's `pubspec.yaml`:
```yaml
dependencies:
  stellar_wallet_kit:
    path: ../stellar_wallet_kit
```
Then run:
```bash
flutter pub get
```

## Quick Start
```dart
import 'package:flutter/material.dart';
import 'package:stellar_wallet_kit/stellar_wallet_kit.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

void main() {
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Stellar Wallet Kit Demo',
        theme: ThemeData(useMaterial3: true),
        home: const HomePage(),
      );
}
```

## Choosing a Wallet
`StellarAccountNotifier` registers `FreighterAdapter` and `AlbedoAdapter` by default. When more than one adapter is registered, `StellarConnectButton` opens `StellarWalletSelector` (a Material 3 bottom sheet) and connects through the chosen adapter:

```dart
// Override registered adapters if you want custom configuration (e.g. callback URL)
final customProvider = ProviderScope(
  overrides: [
    stellarAccountProvider.overrideWith(
      (ref) => StellarAccountNotifier(
        adapters: [
          FreighterAdapter(callbackScheme: 'myapp'),
          AlbedoAdapter(
            callbackUrl: 'https://myapp.example/albedo-callback',
            awaitCallback: true,
          ),
        ],
      ),
    ),
  ],
  child: const MyApp(),
);

// Or open StellarWalletSelector directly and connect via the provider:
final selected = await StellarWalletSelector.show(
  context,
  adapters: ref.read(stellarAccountProvider).adapters,
  activeAdapter: ref.read(stellarAccountProvider).activeAdapter,
);
if (selected != null) {
  await ref.read(stellarAccountProvider.notifier).connectWithAdapter(selected);
}
```

Once connected, `StellarSignRequestSheet` and `ref.read(stellarAccountProvider.notifier).signTransaction(xdr)` route signing through the active adapter.

## Known Limitations

- **Freighter (`FreighterAdapter` / `StellarSignRequestSheet`)**: Uses `SEP‑0007` (`web+stellar:tx`) deep‑link URLs via `url_launcher`. This works on mobile or desktop environments with an app registered to handle `web+stellar:` links, but does **not** work in web browsers (Chrome, etc.) because browser extensions cannot intercept `web+stellar:` URLs. Additionally, `FreighterAdapter.connect()` returns `null` because SEP‑0007 does not provide a synchronous public‑key response in Dart; the host app must supply an address via `connect(address: ...)`.
- **SEP‑0007 callback round-trip**: Per SEP‑0007, the `callback` parameter must be prefixed with `url:` for a wallet to recognize it as a callback target, and the wallet returns the signed XDR via an HTTPS `POST` to that URL — not by re‑opening the calling app's custom URL scheme. This package does not ship an HTTPS callback receiver, so a wallet honoring `callback` will not hand the signed XDR back into the app directly unless you host your own callback endpoint.
- **Albedo (`AlbedoAdapter`)**: Launches `https://albedo.link/confirm` with documented `public_key` and `tx` intent query parameters via `url_launcher`. Per Albedo's intent specification, the `callback` parameter uses the `url:` prefix (`url:<https-endpoint>`) and Albedo submits results via HTTP `POST` form rather than redirecting back to a custom app URI scheme, while interactive Albedo popup flows in browser apps normally rely on `window.postMessage` via `@albedo-link/intent`. Receiving signed payloads synchronously in Dart requires wiring your callback endpoint/deep-link handler into `AlbedoAdapter.handleCallback` or `handleCallbackUri` with `awaitCallback: true`.
- **On-device flows unverified in CI**: Automated tests verify adapter URL generation, callback parsing, provider state transitions, adapter switching, and widget UI using `MockWalletAdapter` and injected `url_launcher` stubs. Live end-to-end signing with external Freighter or Albedo wallets requires testing on a real device/browser.

## Roadmap
- xBull wallet support
- Handle network switch mid‑transaction
- Dark‑theme enhancements
