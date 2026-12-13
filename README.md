<img src="docs/icon.png" width="112" alt="Wandering Forest app icon">

# Wandering Forest

A small macOS menu bar app that shows which processes use the network, where they connect, and how much data they transfer.

## Monitor traffic

- Click the menu bar item to see upload and download rates, totals since launch, and the last 60 samples.
- Choose **Show Activity** to search by app, address, port, or interface. Expand an app to see its connections.
- Select a connection to inspect both endpoints, the process ID, the executable path, and any matching block rules.
- Open **Settings** with Command–Comma to choose the compact or detailed view and configure the menu bar display.

By default, Wandering Forest starts in the menu bar without a Dock icon. While the app has focus, Command–Q closes its windows and keeps monitoring. Choose **Quit Wandering Forest** in the menu bar or press Option–Command–Q to stop monitoring.

Turn off **Settings → Background → Run in menu bar only** to restore the Dock icon and the usual Command–Q behavior.

The app reads the local macOS `nettop` stream once per second. It reports established TCP connections and UDP sockets with a remote endpoint. Short connections between samples can be missed. Totals reflect the traffic observed by the app and can include local traffic. Traffic history stays in memory.

## Build and run

The deployment target is macOS 14 or later. Use Xcode with Icon Composer support. The project was tested with Xcode 27.2 on Apple silicon.

Open `WanderingForest.xcodeproj`, select **My Mac**, and press Command–R. You can also build a local Release copy from the repository root.

```sh
xcodebuild -project WanderingForest.xcodeproj -scheme WanderingForest \
  -configuration Release -destination 'platform=macOS' \
  -derivedDataPath .build build
open ".build/Build/Products/Release/Wandering Forest.app"
```

The build uses ad hoc signing for local use. If you change the project structure, edit `project.yml` and run `xcodegen generate`. The checked-in project already includes the icon and all source files.

## Experimental firewall controls

Monitoring runs without administrator approval. Changing a rule requires administrator approval and uses the macOS packet filter (PF). The app manages rules in its own anchor under the standard macOS wildcard anchor.

- **This connection** matches both IP addresses, both ports, and the protocol. An app can reconnect on another local port.
- **Endpoint for all apps** matches the remote IP address, port, and protocol across the Mac. Other apps that share the endpoint can lose access.

Use **Rules** to remove a block. Quitting the app leaves rules in place until removal or a restart. Existing PF states may continue to pass traffic.

Live tests verified blocking and recovery for new IPv4 TCP connections. The tests covered a single remote connection and a loopback endpoint with two clients. Other connections and the control port stayed reachable. Live UDP and IPv6 enforcement remain unverified. Do not rely on these controls for security.
