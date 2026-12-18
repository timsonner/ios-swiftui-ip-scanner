# IP Scanner

IP Scanner is a local-first SwiftUI app for iOS that discovers devices on your Wi-Fi or Ethernet subnet. It detects your active IPv4 network, scans private and link-local ranges with bounded concurrency, merges Bonjour services, and shows host details including optional web previews for HTTP and HTTPS services on your LAN.

All probing stays on your device. The app does not call third-party DNS, geolocation, or analytics services.

## Features

- Automatic subnet detection from active interfaces (prefers Wi-Fi `en0`)
- Custom CIDR entry with validation (private or link-local only, maximum 1,024 addresses)
- TCP liveness checks and common port status on host detail
- Bonjour browsing for common service types
- Saved scan history (last 20 scans) stored locally as JSON
- Optional `WKWebView` preview with HTTP status, page title, and response headers when port 80 or 443 is open

## Permissions

iOS will prompt for local network access the first time you scan or browse services. The usage string is in `Info.plist` (`NSLocalNetworkUsageDescription`).

## Requirements

- iOS 17 or later for device builds
- [xtool](https://github.com/xtool-org/xtool) for packaging and deploy
- Swift 6 toolchain for development and tests

## Build and run (xtool)

```bash
xtool dev
```

Configure signing in Xcode or xtool as you normally would for `com.timsonner.IPScanner`.

## Tests (Linux-friendly core)

Core parsing, subnet math, formatting, search, and history logic live in `IPScannerCore` and run without Apple frameworks:

```bash
swift build --target IPScannerCore
swift test
```

## Project layout

- `Package.swift` SwiftPM manifest (`IPScannerCore`, `IPScanner`, tests)
- `xtool.yml` bundle metadata and icon paths
- `Info.plist` local network, Bonjour, and ATS local networking keys
- `Sources/IPScannerCore` portable models and networking math
- `Sources/IPScanner` SwiftUI app and Network.framework probes
- `Tests/IPScannerCoreTests` unit tests

Scan only networks you own or have permission to assess.