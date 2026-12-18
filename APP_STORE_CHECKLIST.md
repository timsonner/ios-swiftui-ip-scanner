# App Store checklist

## Identity

- Bundle ID: `com.timsonner.IPScanner`
- App Store category: Utilities or Developer Tools
- Display name: IP Scanner

## Local network

- `NSLocalNetworkUsageDescription` explains on-device LAN scanning.
- `NSBonjourServices` lists the mDNS service types browsed during discovery.
- `NSAppTransportSecurity` `NSAllowsLocalNetworking` is enabled so HTTP devices on the LAN can be previewed without disabling global ATS.

## Privacy

- Privacy manifest: `PrivacyInfo.xcprivacy`
- Tracking: `NSPrivacyTracking` false
- Collected data types: none
- App Store privacy label: Data Not Collected

## Signing

- Entitlements template: `IPScanner.entitlements` (empty skeleton; add `com.apple.developer.networking.multicast` only if multicast beyond Bonjour is required later)
- `ITSAppUsesNonExemptEncryption` false in `Info.plist`

## Build

- SwiftPM product `IPScanner` via `xtool.yml`
- App icon: `Resources/AppIcon.png`
- Brand mark: `Sources/IPScanner/Resources/BrandMark.png`