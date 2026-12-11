# Official Meshtastic protobuf definitions

MeshEver uses the Meshtastic wire protocol to communicate with radios. The 12
`.proto` files in this directory are an unmodified snapshot from the Meshtastic
project. MeshEver implements its own Bluetooth client and session handling.

- Source: https://github.com/meshtastic/protobufs
- Commit: `51028ca5a6945c76d3977c2bb803f9947d319ac5`
- Retrieved: 2026-09-24
- Included: `mesh.proto`, `admin.proto`, and their transitive Meshtastic imports,
  unmodified.
- Generated Dart output: `../../lib/generated/meshtastic/`
- Dart generator: `protoc_plugin` 25.1.0
- Protobuf compiler: `libprotoc` 31.1 (from `grpcio-tools` 1.80.0)
- Runtime: Dart `protobuf` 6.x.

## License and generated files

The schemas retain the [upstream GPL v3 license](LICENSE). For the public release
on 11 December 2026, Smart PSA included two outputs derived from these schemas:

- The [Dart bindings](../../lib/generated/meshtastic/) generated with `protoc`.
- The [settings metadata](../../lib/radio/meshtastic_field_metadata.dart) extracted
  from the protobuf field options, including Meshtastic's labels and descriptions.

Both outputs retain the upstream license. MeshEver’s own code is licensed under
[AGPL-3.0-only](../../LICENSE). Section 13 of both licenses permits combining
these parts and distributing the resulting app.

Protocol reference: https://meshtastic.org/docs/development/device/client-api/

## Local device settings

The local admin client is independently implemented with `AdminMessage` from the
same pinned protobuf snapshot. Requests target only the connected device, use
`from=0`, and pair responses with the requested packet ID and response variant.
Channel read requests use `index + 1`; writes include the most recently returned
session passkey. Read settings are cloned before changing exposed fields so that
unrelated configuration and protobuf unknown fields survive edits. Private device
identity keys are never shown in the UI or persisted by the app.

Official protocol behavior was checked against the protobuf comments and the
[firmware admin handler](https://github.com/meshtastic/firmware/blob/develop/src/modules/AdminModule.cpp).
Firmware implementation code is not included. Configuration changes can restart
the device and close BLE before a reply; such writes must remain unverified until
settings are read again.

## Direct messages

The independently implemented client explicitly requests PKI for direct text
messages (`pki_encrypted=true`, channel 0). If a recipient's 32-byte public key
is already in the downloaded NodeDB, the client supplies it to let the firmware
check the intended key. The radio performs encryption and retains private keys.
Missing keys or unavailable PKI produce a firmware routing error; MeshEver does
not retry via legacy shared-channel encryption. BLE handoff is reported
separately from delivery: a completed write is not a remote ACK.

Behavior verified against the official firmware's
[Router.cpp](https://github.com/meshtastic/firmware/blob/develop/src/mesh/Router.cpp)
send/encryption path on 2026-09-24. Firmware implementation code is not included.

## Message acknowledgements

Text packets request acknowledgements and retain a bounded correlation record in
one BLE session. Queue acceptance and a completed Bluetooth write never confirm
a message. A direct message requires an explicit `ROUTING_APP` / `Routing.NONE`
response from its intended recipient to the local node with its request ID.
A local implicit ACK for a direct message is ignored. Invalid or unverifiable
ACK proofs, explicit MQTT/API/UDP transports, wrong channels and unrelated
requests are ignored. Legacy acknowledgements without proof remain protocol
acknowledgements, not cryptographic delivery proofs or read receipts.

Channel messages use Meshtastic's local implicit ACK after an overheard relay;
this does not confirm delivery to every participant. The firmware currently
synthesizes that ACK before checking whether the overheard packet arrived via
MQTT, and the synthesized packet loses the original transport metadata. The
Companion API therefore cannot exclude that hidden MQTT case, even though
MeshEver rejects explicitly marked MQTT acknowledgements. This limitation was
verified in the official
[ReliableRouter.cpp](https://github.com/meshtastic/firmware/blob/master/src/mesh/ReliableRouter.cpp)
and [MeshModule.cpp](https://github.com/meshtastic/firmware/blob/master/src/mesh/MeshModule.cpp)
on 2026-09-24. No firmware implementation is included.

## Position settings

GPS mode, broadcast intervals, Smart Position and fixed coordinates use official
position configuration and admin protobufs. Unexposed fields survive writes.
Fixed coordinates use `set_fixed_position` / `remove_fixed_position`; a matching
full configuration download must then return this radio's own NodeDB position
before the write is verified and the map is updated. A write interrupted by a
restart remains unverified. Multi-command edits may be partially applied.

Official [AdminModule.cpp](https://github.com/meshtastic/firmware/blob/master/src/modules/AdminModule.cpp)
shows that setting a fixed position can immediately broadcast it. The UI must
not describe saving those coordinates as a local-only action. Position config
changes can restart the firmware; fixed coordinates are written first.

## Regeneration

Install `protoc` and Dart's `protoc_plugin` 25.1.0, then run:

```sh
python3 third_party/meshtastic/generate.py
```

The script accepts `--protoc` and `--plugin` executable paths. To regenerate the
settings metadata from the same schemas, run these commands from the repository
root with the project's Dart SDK:

```sh
python3 tool/generate_settings_metadata.py
dart format lib/radio/meshtastic_field_metadata.dart
```

All generated files are checked in. An ordinary app build can use them directly.
[SOURCES.json](SOURCES.json) records the upstream commit and SHA-256 checksums
for all 12 schemas and the license.
