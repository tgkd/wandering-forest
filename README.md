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

In Xcode, select the same Apple Developer team for WanderingForest and ForestFilter. Both targets use automatic signing. Use unique bundle identifiers if the defaults are already registered by another team. The filter identifier must be the app identifier with `.filter` appended.

For a development build, set `TEAM_ID` to your Apple Developer team ID and run the following command. Automatic provisioning can register identifiers and create development profiles on that team.

```sh
xcodebuild -project WanderingForest.xcodeproj -scheme WanderingForest \
  -configuration Release -destination 'platform=macOS' \
  -derivedDataPath .build -allowProvisioningUpdates DEVELOPMENT_TEAM="$TEAM_ID" build
```

Install the signed `.build/Build/Products/Release/Wandering Forest.app` in Applications. On the first app block, approve the system extension and network filter when macOS prompts you. macOS can require notarization before it loads a system extension. A successful build alone does not verify enforcement.

Edit `project.yml` and run `xcodegen generate` to change the project structure. Run the policy tests with `xcodebuild test -project WanderingForest.xcodeproj -scheme PolicyTests -destination 'platform=macOS' -parallel-testing-enabled NO`.

## Experimental firewall controls

- **App switch** in the compact view requests a block on new socket flows, including reconnects. It covers the whole group even during a search. The network filter matches the path of the outer app bundle, including nested helpers, or the executable path for command-line tools. It checks the originating app and the process that opens the socket. These rules apply across the Mac and persist after restart. Existing connections can continue. Moving an app changes its path. Another executable at the blocked path inherits the rule. If neither path can be resolved, the filter allows the flow.
- **Connection switch** in either view controls a separate macOS packet filter (PF) rule for both addresses, both ports and the protocol. Changes require administrator approval. Existing PF states can continue and reconnects can use another port. The app uses its own anchor under the standard macOS wildcard anchor. These rules expire at restart.
- **Rules** lets you remove either kind of rule even after the row disappears. Removing one rule leaves the others in place. The **All apps** link opens Rules for endpoint blocks saved by earlier versions. Quitting the monitor leaves rules in place.

Live tests verified PF blocking and recovery for new IPv4 TCP connections. The tests covered a single remote connection and a loopback endpoint with two clients. Other connections and the control port stayed reachable. App filtering, UDP and IPv6 enforcement still need live verification. Do not rely on these controls for security.
