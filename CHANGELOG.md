# Changelog

All notable changes to this project will be documented in this file.

## [0.2.0] - 2026-12-07
### Added
- `StellarWalletAdapter` abstract interface (`id`, `displayName`, `connect`, `disconnect`, `signTransaction`).
- `FreighterAdapter` implementing `StellarWalletAdapter` (refactored from `FreighterService`, with a deprecated `FreighterService` typedef retained for backwards compatibility).
- `AlbedoAdapter` implementing Albedo's `public_key` and `tx` web intent flow (`https://albedo.link/confirm`) via `url_launcher` with `handleCallback` / `handleCallbackUri` callback parsing (`AlbedoPublicKeyResult`, `AlbedoTxResult`).
- `StellarWalletSelector` Material 3 bottom sheet widget themed via `Theme.of(context)`.
- Adapter-aware `StellarAccountState` and `StellarAccountNotifier` (`adapters`, `activeAdapter`, `setAdapters`, `selectAdapter`, `connectWithAdapter`, `signTransaction`).
- `MockWalletAdapter` plus unit and widget tests covering adapter connection, switching, signing, and wallet selector interaction.

### Changed
- Updated `StellarConnectButton` to open `StellarWalletSelector` when more than one adapter is registered and connect directly when a single adapter is registered.
- Updated `StellarSignRequestSheet` to route transaction signing through the active `StellarWalletAdapter` on `stellarAccountProvider`.

## [0.1.0] - 2026-08-31
### Added
- Initial scaffold with README, .gitignore, LICENSE, pubspec.
- Riverpod based `StellarAccountProvider` with state management and unit tests.
- Freighter integration service and widgets:
  - `StellarConnectButton`
  - `StellarAddressChip`
  - `StellarBalanceDisplay`
  - `StellarNetworkSwitcher`
  - `StellarSignRequestSheet`
- Example app demonstrating full flow (connect → balance → sign/pay).
- GitHub Actions workflow for running Flutter tests on push/PR.
- Issue backlog with roadmap items.
