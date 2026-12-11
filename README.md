# MeshEver

MeshEver connects an Android phone, iPhone or iPad to up to three Meshtastic or MeshCore radios over Bluetooth. You can read channel messages, send direct messages and see the nodes each radio knows about. Each radio keeps its own channels, contacts and chat history.

With two radios connected, you can bridge a private channel on one to a private channel on the other. The phone forwards text in both directions. This also works between Meshtastic and MeshCore. Both channels must use private keys. MeshCore radios need Companion firmware.

## Run it

Use Flutter 3.47.6 with Dart 3.13.5. For Android you need the Android SDK and Java 17. For iOS you need a Mac with Xcode and CocoaPods. MeshEver runs on Android 8 or later and iOS or iPadOS 15 or later.

From the project directory, install the dependencies and list your devices:

```sh
flutter pub get
flutter devices
```

On Android, use the preview flavor to install a development copy alongside the store app:

```sh
flutter run --flavor preview -d <android-device-id>
```

On an iPhone or iPad, select your signing team and a bundle identifier you control for the Runner target in `ios/Runner.xcworkspace`. Then run:

```sh
flutter run -d <ios-device-id>
```

Use a physical device to test Bluetooth. You can run the unit and widget tests without a radio:

```sh
flutter analyze
flutter test
```

## Working on the app

The radio clients live in `lib/radio/`. Text forwarding is in `lib/bridge/`. Android and iOS handle background execution and notifications in their respective platform directories. The iOS map uses MapKit. The Android map uses OpenStreetMap tiles.

The Meshtastic protobuf definitions and generated Dart bindings are checked in. You only need the protobuf compiler when changing those bindings. [Protobuf sources and regeneration instructions](third_party/meshtastic/README.md)

## License

Copyright © 2026 Smart PSA GmbH. MeshEver's own source code is licensed under the GNU Affero General Public License, version 3 only (`AGPL-3.0-only`). The full terms are in [LICENSE](LICENSE).

The Meshtastic protobuf definitions, the bindings generated from them and the extracted field descriptions retain their [upstream GPL v3 license](third_party/meshtastic/LICENSE). The bundled Material Icons font has a separate [attribution and license](third_party/material_icons/NOTICE). This source distribution includes a generic app icon.
