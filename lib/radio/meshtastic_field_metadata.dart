const Map<String, Map<String, Object>> meshtasticFieldMetadata = {
  "Config.DeviceConfig.role": {"label": "Device Role"},
  "Config.DeviceConfig.serialEnabled": {"deprecated": true},
  "Config.DeviceConfig.buttonGpio": {
    "label": "Button GPIO",
    "description":
        "GPIO pin for the user button, can be remapped on boards with multiple buttons",
  },
  "Config.DeviceConfig.buzzerGpio": {
    "label": "Buzzer GPIO",
    "description": "GPIO pin for the PWM buzzer",
  },
  "Config.DeviceConfig.rebroadcastMode": {"label": "Rebroadcast Mode"},
  "Config.DeviceConfig.nodeInfoBroadcastSecs": {
    "label": "Node Info Broadcast Interval",
    "description":
        "How often node information is sent. Defaults to 900 seconds.",
    "unit": "s",
  },
  "Config.DeviceConfig.doubleTapAsButtonPress": {
    "label": "Double Tap as Button",
    "description":
        "Treat double tap on supported accelerometers as a user button press.",
  },
  "Config.DeviceConfig.isManaged": {"deprecated": true},
  "Config.DeviceConfig.disableTripleClick": {
    "label": "Disable Triple Click",
    "description": "Disables the user button triple-press shortcut.",
  },
  "Config.DeviceConfig.tzdef": {
    "label": "Time Zone",
    "description": "POSIX timezone definition string",
  },
  "Config.DeviceConfig.ledHeartbeatDisabled": {
    "label": "LED Heartbeat",
    "description":
        "Controls the blinking LED on the device.  For most devices this will control one of the up to 4 LEDS, the charger and GPS LEDs are not controllable.",
  },
  "Config.DeviceConfig.buzzerMode": {"sinceFirmware": "2.7.0"},
  "Config.PositionConfig.positionBroadcastSecs": {
    "label": "Broadcast Interval",
    "description":
        "The longest a node will go without broadcasting a position.",
    "unit": "s",
  },
  "Config.PositionConfig.positionBroadcastSmartEnabled": {
    "label": "Smart Position",
  },
  "Config.PositionConfig.fixedPosition": {
    "label": "Fixed Position",
    "description":
        "The last known latitude, longitude and altitude are broadcast over the mesh on the position interval, rather than a live GPS fix.",
  },
  "Config.PositionConfig.gpsEnabled": {"deprecated": true},
  "Config.PositionConfig.gpsUpdateInterval": {
    "label": "Update Interval",
    "description": "How often to try to get a GPS position.",
    "unit": "s",
  },
  "Config.PositionConfig.gpsAttemptTime": {"deprecated": true},
  "Config.PositionConfig.positionFlags": {
    "label": "Position Flags",
    "description":
        "Optional fields to include when assembling position messages",
  },
  "Config.PositionConfig.rxGpio": {
    "label": "GPS Receive GPIO",
    "description": "GPIO pin for GPS RX",
  },
  "Config.PositionConfig.txGpio": {
    "label": "GPS Transmit GPIO",
    "description": "GPIO pin for GPS TX",
  },
  "Config.PositionConfig.broadcastSmartMinimumDistance": {
    "label": "Minimum Distance",
    "description":
        "The minimum change in distance before a smart position broadcast is considered.",
    "unit": "m",
  },
  "Config.PositionConfig.broadcastSmartMinimumIntervalSecs": {
    "label": "Minimum Interval",
    "description":
        "The shortest interval between position updates once the minimum distance has been met.",
    "unit": "s",
  },
  "Config.PositionConfig.gpsEnGpio": {
    "label": "GPS EN GPIO",
    "description": "GPIO pin for GPS enable",
  },
  "Config.PositionConfig.gpsMode": {"label": "GPS Mode"},
  "Config.PowerConfig.isPowerSaving": {
    "label": "Power Saving",
    "description":
        "Will sleep everything as much as possible, for the tracker and sensor role this will also include the lora radio. Don't use this setting if you want to use your device with the phone apps or are using a device without a user button.",
  },
  "Config.PowerConfig.onBatteryShutdownAfterSecs": {
    "label": "Shutdown on Power Loss",
    "description":
        "How long after external power is removed before the device powers off. Zero to disable.",
    "unit": "s",
  },
  "Config.PowerConfig.adcMultiplierOverride": {"label": "ADC Override"},
  "Config.PowerConfig.waitBluetoothSecs": {
    "label": "Wait for Bluetooth Duration",
  },
  "Config.NetworkConfig.IpV4Config.ip": {"label": "IP"},
  "Config.NetworkConfig.IpV4Config.gateway": {"label": "Gateway"},
  "Config.NetworkConfig.IpV4Config.subnet": {"label": "Subnet"},
  "Config.NetworkConfig.IpV4Config.dns": {"label": "DNS"},
  "Config.NetworkConfig.wifiEnabled": {
    "label": "WiFi Enabled",
    "description":
        "Enabling WiFi will disable the bluetooth connection to the app.",
  },
  "Config.NetworkConfig.wifiSsid": {
    "label": "SSID",
    "description": "WiFi network name to connect to",
  },
  "Config.NetworkConfig.wifiPsk": {
    "label": "Password",
    "description": "WiFi password for authentication",
  },
  "Config.NetworkConfig.ntpServer": {
    "label": "NTP Server",
    "description": "NTP server address. Defaults to meshtastic.pool.ntp.org",
  },
  "Config.NetworkConfig.ethEnabled": {
    "label": "Ethernet Enabled",
    "description":
        "Enabling Ethernet will disable the bluetooth connection to the app.",
  },
  "Config.NetworkConfig.addressMode": {"label": "Address Mode"},
  "Config.NetworkConfig.rsyslogServer": {"label": "Rsyslog Server"},
  "Config.NetworkConfig.enabledProtocols": {
    "label": "Enabled Protocols",
    "description":
        "Enable broadcasting packets via UDP over the local network.",
    "sinceFirmware": "2.6.0",
  },
  "Config.NetworkConfig.ipv6Enabled": {"sinceFirmware": "2.7.16"},
  "Config.DisplayConfig.screenOnSecs": {
    "label": "Screen on for",
    "description":
        "How long the screen remains on after the user button is pressed or messages are received.",
    "unit": "s",
  },
  "Config.DisplayConfig.gpsFormat": {"deprecated": true},
  "Config.DisplayConfig.autoScreenCarouselSecs": {
    "label": "Carousel Interval",
    "description":
        "Automatically moves to the next screen page, like a carousel, on this interval.",
    "unit": "s",
  },
  "Config.DisplayConfig.compassNorthTop": {
    "label": "Always point north",
    "description":
        "The compass heading on the screen outside of the circle will always point north.",
    "deprecated": true,
  },
  "Config.DisplayConfig.flipScreen": {
    "label": "Flip Screen",
    "description": "Flip screen vertically",
  },
  "Config.DisplayConfig.units": {
    "label": "Display Units",
    "description": "Units shown on the device screen.",
  },
  "Config.DisplayConfig.oled": {
    "label": "OLED Type",
    "description": "Override automatic OLED screen detection.",
  },
  "Config.DisplayConfig.displaymode": {
    "label": "Display Mode",
    "description": "Override default screen layout.",
  },
  "Config.DisplayConfig.headingBold": {
    "label": "Bold Heading",
    "description": "Bold the heading text on the screen.",
  },
  "Config.DisplayConfig.wakeOnTapOrMotion": {
    "label": "Wake Screen on tap or motion",
    "description": "Requires that there be an accelerometer on your device.",
  },
  "Config.DisplayConfig.compassOrientation": {
    "label": "Compass Orientation",
    "description":
        "Indicates how to rotate or invert the compass output for accurate display.",
  },
  "Config.DisplayConfig.use_12hClock": {
    "label": "12 Hour Clock",
    "description": "Sets the screen clock format to 12-hour.",
    "sinceFirmware": "2.5.22",
  },
  "Config.DisplayConfig.useLongNodeName": {"sinceFirmware": "2.7.13"},
  "Config.DisplayConfig.enableMessageBubbles": {"sinceFirmware": "2.7.19"},
  "Config.LoRaConfig.usePreset": {
    "label": "Use Preset",
    "description":
        "Use the modem preset settings instead of a manual bandwidth, spread factor and coding rate",
  },
  "Config.LoRaConfig.modemPreset": {"label": "Presets"},
  "Config.LoRaConfig.bandwidth": {"label": "Bandwidth", "unit": "kHz"},
  "Config.LoRaConfig.spreadFactor": {
    "label": "Spread Factor",
    "description": "Number of chirps per symbol, as 2 raised to this value.",
    "minimum": 5.0,
    "maximum": 12.0,
  },
  "Config.LoRaConfig.codingRate": {"label": "Coding Rate"},
  "Config.LoRaConfig.region": {
    "label": "Region",
    "description": "The region where you will be using your radios.",
  },
  "Config.LoRaConfig.hopLimit": {
    "label": "Hop Limit",
    "description":
        "How many times a message may be repeated before it stops being forwarded.",
    "minimum": 0.0,
    "maximum": 7.0,
  },
  "Config.LoRaConfig.txEnabled": {
    "label": "Transmit Enabled",
    "description":
        "Allow the LoRa radio to transmit. Turn off while hot-swapping antennas or bench testing.",
  },
  "Config.LoRaConfig.txPower": {
    "label": "Transmit Power",
    "description":
        "Radio transmit power. Leave at zero to use the highest level legal for the region, which is what most radios should use.",
    "unit": "dBm",
    "minimum": 0.0,
    "maximum": 30.0,
  },
  "Config.LoRaConfig.channelNum": {
    "label": "Frequency Slot",
    "description":
        "Your node’s operating frequency is calculated based on the region, modem preset, and this field. When 0, the slot is automatically calculated based on the primary channel name.",
  },
  "Config.LoRaConfig.overrideDutyCycle": {"label": "Override Duty Cycle"},
  "Config.LoRaConfig.sx126xRxBoostedGain": {
    "label": "RX Boosted Gain",
    "description": "Enable RX boosted gain mode on SX126X based radios",
  },
  "Config.LoRaConfig.overrideFrequency": {"label": "Frequency Override"},
  "Config.LoRaConfig.paFanDisabled": {"label": "PA Fan Disabled"},
  "Config.LoRaConfig.ignoreIncoming": {"label": "Ignore Incoming"},
  "Config.LoRaConfig.ignoreMqtt": {
    "label": "Ignore MQTT",
    "description":
        "Ignore packets received over LoRa that travelled via MQTT anywhere on their path.",
  },
  "Config.LoRaConfig.configOkToMqtt": {"label": "Ok to MQTT"},
  "Config.LoRaConfig.femLnaMode": {"sinceFirmware": "2.7.20"},
  "Config.BluetoothConfig.enabled": {
    "label": "Bluetooth Enabled",
    "description": "Enable Bluetooth on the device",
  },
  "Config.BluetoothConfig.mode": {
    "label": "Pairing Mode",
    "description": "Bluetooth pairing strategy",
  },
  "Config.BluetoothConfig.fixedPin": {
    "label": "Fixed Pin",
    "description":
        "Fixed PIN for Bluetooth pairing. Used when pairing mode is set to fixed PIN",
  },
  "Config.SecurityConfig.publicKey": {
    "label": "Public Key",
    "description":
        "Generated from your private key and sent out to other nodes on the mesh to allow them to compute a shared secret key",
  },
  "Config.SecurityConfig.privateKey": {
    "label": "Private Key",
    "description": "Used to create a shared key with a remote device",
  },
  "Config.SecurityConfig.adminKey": {
    "label": "Admin Key",
    "description":
        "The public key authorized to send admin messages to this node",
  },
  "Config.SecurityConfig.isManaged": {
    "label": "Managed Device",
    "description":
        "Device is managed by a mesh administrator, the user is unable to access any of the device settings.",
  },
  "Config.SecurityConfig.serialEnabled": {
    "label": "Serial Console",
    "description": "Serial Console over the Stream API.",
  },
  "Config.SecurityConfig.debugLogApiEnabled": {
    "label": "Debug Logs",
    "description":
        "Output live debug logging over serial, view and export position-redacted device logs over Bluetooth.",
  },
  "Config.SecurityConfig.packetSignaturePolicy": {"sinceFirmware": "2.8.0"},
  "ModuleConfig.MQTTConfig.enabled": {
    "label": "MQTT Enabled",
    "description": "Enable MQTT gateway",
  },
  "ModuleConfig.MQTTConfig.address": {
    "label": "Address",
    "description": "MQTT server address",
  },
  "ModuleConfig.MQTTConfig.username": {
    "label": "Username",
    "description": "MQTT username",
  },
  "ModuleConfig.MQTTConfig.password": {
    "label": "Password",
    "description": "MQTT password",
  },
  "ModuleConfig.MQTTConfig.encryptionEnabled": {
    "label": "Encryption Enabled",
    "description": "Send encrypted packets to MQTT",
  },
  "ModuleConfig.MQTTConfig.jsonEnabled": {"deprecated": true},
  "ModuleConfig.MQTTConfig.tlsEnabled": {
    "label": "TLS Enabled",
    "description": "TLS is required for the public Meshtastic MQTT server.",
  },
  "ModuleConfig.MQTTConfig.root": {
    "label": "Root Topic",
    "description": "MQTT root topic",
  },
  "ModuleConfig.MQTTConfig.proxyToClientEnabled": {
    "label": "MQTT Client Proxy",
    "description":
        "Utilizes the network connection on your phone to connect to MQTT.",
  },
  "ModuleConfig.MQTTConfig.mapReportingEnabled": {
    "label": "Map Reporting",
    "description":
        "Your node will periodically send an unencrypted map report packet to the configured MQTT server, this includes id, short and long name, approximate location, hardware model, role, firmware version, LoRa region, modem preset and primary channel name.",
  },
  "ModuleConfig.MapReportSettings.publishIntervalSecs": {
    "label": "Map Publish Interval",
    "description": "How often a map report is published.",
    "unit": "s",
  },
  "ModuleConfig.MapReportSettings.shouldReportLocation": {
    "label": "Report Location",
    "description":
        "I have read and understand the above. I voluntarily consent to the unencrypted transmission of my node data via MQTT.",
    "sinceFirmware": "2.6.8",
  },
  "ModuleConfig.NeighborInfoConfig.enabled": {
    "label": "Neighbor Info Enabled",
    "description":
        "Enable neighbor info broadcasting. Periodically sends information about directly-heard neighbors to help visualize mesh topology.",
  },
  "ModuleConfig.NeighborInfoConfig.updateInterval": {
    "label": "Update Interval",
    "description": "How often to broadcast neighbor info.",
    "unit": "s",
  },
  "ModuleConfig.NeighborInfoConfig.transmitOverLora": {
    "label": "Transmit over LoRa",
    "description":
        "Whether to transmit neighbor info over LoRa in addition to MQTT and PhoneAPI. Not available on channels with default key and name.",
  },
  "ModuleConfig.DetectionSensorConfig.enabled": {
    "label": "Detection Sensor Enabled",
    "description":
        "Enables the detection sensor module, it needs to be enabled on both the node with the sensor, and any nodes that you want to receive detection sensor text messages or view the detection sensor log and chart.",
  },
  "ModuleConfig.DetectionSensorConfig.minimumBroadcastSecs": {
    "label": "Minimum time between detection broadcasts",
    "description": "Minimum time between detection broadcasts.",
    "unit": "s",
  },
  "ModuleConfig.DetectionSensorConfig.stateBroadcastSecs": {
    "label": "State Broadcast Interval",
    "description":
        "How often to send the detection sensor state to the mesh, whether or not anything was detected.",
    "unit": "s",
  },
  "ModuleConfig.DetectionSensorConfig.sendBell": {
    "label": "Send Bell",
    "description":
        "Send ASCII bell with alert message. Useful for triggering external notification on bell.",
  },
  "ModuleConfig.DetectionSensorConfig.name": {
    "label": "Name",
    "description": "Sensor name for mesh messages",
  },
  "ModuleConfig.DetectionSensorConfig.monitorPin": {
    "label": "GPIO Pin to monitor",
    "description": "GPIO pin watched for state changes.",
  },
  "ModuleConfig.DetectionSensorConfig.detectionTriggerType": {
    "label": "TriggerType",
    "description": "Type of trigger event",
  },
  "ModuleConfig.DetectionSensorConfig.usePullup": {
    "label": "Uses pullup resistor",
    "description":
        "Whether or not use INPUT_PULLUP mode for GPIO pin. Only applicable if the board uses pull-up resistors on the pin",
  },
  "ModuleConfig.AudioConfig.codec2Enabled": {
    "label": "Codec2 Enabled",
    "description":
        "Enable Codec2 audio encoding/decoding for voice communication over the mesh.",
  },
  "ModuleConfig.AudioConfig.pttPin": {
    "label": "PTT Pin",
    "description": "Push-to-talk GPIO pin number.",
  },
  "ModuleConfig.AudioConfig.bitrate": {
    "label": "Bitrate",
    "description":
        "The Codec2 bitrate to use. The sample rate is always 8 kHz. Lower bitrates use less bandwidth but reduce audio quality.",
  },
  "ModuleConfig.AudioConfig.i2sWs": {"label": "I2S WS"},
  "ModuleConfig.AudioConfig.i2sSd": {"label": "I2S SD"},
  "ModuleConfig.AudioConfig.i2sDin": {"label": "I2S DIN"},
  "ModuleConfig.AudioConfig.i2sSck": {"label": "I2S SCK"},
  "ModuleConfig.PaxcounterConfig.enabled": {
    "label": "PAX Counter Enabled",
    "description":
        "When enabled the PAX Counter module counts the number of people passing by using WiFi and Bluetooth. Both WiFI and Bluetooth must be disabled for PAX counter to work.",
  },
  "ModuleConfig.PaxcounterConfig.paxcounterUpdateInterval": {
    "label": "Update Interval",
    "description":
        "How often we can send a message to the mesh when people are detected.",
    "unit": "s",
  },
  "ModuleConfig.PaxcounterConfig.wifiThreshold": {
    "label": "WiFi Threshold",
    "description": "RSSI threshold for counting WiFi devices.",
    "unit": "dBm",
  },
  "ModuleConfig.PaxcounterConfig.bleThreshold": {
    "label": "BLE Threshold",
    "description": "RSSI threshold for counting BLE devices.",
    "unit": "dBm",
  },
  "ModuleConfig.TrafficManagementConfig.positionMinIntervalSecs": {
    "label": "Minimum Position Interval",
    "description":
        "Positions from the same node arriving sooner than this are dropped.",
    "unit": "s",
  },
  "ModuleConfig.TrafficManagementConfig.nodeinfoDirectResponseMaxHops": {
    "label": "Direct NodeInfo Max Hops",
    "description": "Only answer requestors within this many hops.",
  },
  "ModuleConfig.TrafficManagementConfig.rateLimitWindowSecs": {
    "label": "Rate Limit Window",
    "description": "The time window packets are counted over.",
    "unit": "s",
  },
  "ModuleConfig.TrafficManagementConfig.rateLimitMaxPackets": {
    "label": "Rate Limit Max Packets",
    "description": "The most packets one node may send per window.",
  },
  "ModuleConfig.TrafficManagementConfig.unknownPacketThreshold": {
    "label": "Unknown Packet Threshold",
    "description": "How many per window before the sender is dropped.",
  },
  "ModuleConfig.SerialConfig.enabled": {
    "label": "Serial Enabled",
    "description": "Enable serial module",
  },
  "ModuleConfig.SerialConfig.echo": {
    "label": "Echo",
    "description":
        "If set, any packets you send will be echoed back to your device.",
  },
  "ModuleConfig.SerialConfig.rxd": {
    "label": "Receive data (rxd) GPIO pin",
    "description": "RX pin number",
  },
  "ModuleConfig.SerialConfig.txd": {
    "label": "Transmit data (txd) GPIO pin",
    "description": "TX pin number",
  },
  "ModuleConfig.SerialConfig.baud": {
    "label": "Baud",
    "description": "Serial baud rate",
  },
  "ModuleConfig.SerialConfig.timeout": {
    "label": "Timeout",
    "description":
        "The amount of time to wait before we consider your packet as done.",
  },
  "ModuleConfig.SerialConfig.mode": {
    "label": "Mode",
    "description": "Serial module operation mode",
  },
  "ModuleConfig.ExternalNotificationConfig.enabled": {
    "label": "External Notification Enabled",
    "description": "Enable external notifications",
  },
  "ModuleConfig.ExternalNotificationConfig.outputMs": {
    "label": "GPIO Output Duration",
    "description": "In GPIO mode, how long to keep the output on.",
    "unit": "ms",
  },
  "ModuleConfig.ExternalNotificationConfig.output": {
    "label": "Output pin GPIO",
    "description":
        "GPIO pin driven on notification. Defaults to the board's EXT_NOTIFY_OUT pin.",
  },
  "ModuleConfig.ExternalNotificationConfig.outputVibra": {
    "label": "Output pin vibra GPIO",
    "description": "Vibration motor output pin",
  },
  "ModuleConfig.ExternalNotificationConfig.outputBuzzer": {
    "label": "Output pin buzzer GPIO",
    "description": "Buzzer output pin",
  },
  "ModuleConfig.ExternalNotificationConfig.active": {
    "label": "Active",
    "description":
        "If enabled, the 'output' Pin will be pulled active high, disabled means active low.",
  },
  "ModuleConfig.ExternalNotificationConfig.alertMessage": {
    "label": "Alert when receiving a message",
    "description": "Alert on incoming message",
  },
  "ModuleConfig.ExternalNotificationConfig.alertMessageVibra": {
    "label": "Vibra Motor Alert",
    "description": "Alert GPIO vibra motor when receiving a message",
  },
  "ModuleConfig.ExternalNotificationConfig.alertMessageBuzzer": {
    "label": "Alert GPIO buzzer when receiving a message",
    "description": "Buzz on incoming message",
  },
  "ModuleConfig.ExternalNotificationConfig.alertBell": {
    "label": "Alert when receiving a bell",
    "description": "Alert on bell character",
  },
  "ModuleConfig.ExternalNotificationConfig.alertBellVibra": {
    "label": "Alert GPIO vibra motor when receiving a bell",
    "description": "Vibrate on bell character",
  },
  "ModuleConfig.ExternalNotificationConfig.alertBellBuzzer": {
    "label": "Alert GPIO buzzer when receiving a bell",
    "description": "Buzz on bell character",
  },
  "ModuleConfig.ExternalNotificationConfig.usePwm": {
    "label": "Use PWM Buzzer",
    "description":
        "Use a PWM output (like the RAK Buzzer) for tunes instead of an on/off output. This will ignore the output, output duration and active settings and use the device config buzzer GPIO option instead.",
  },
  "ModuleConfig.ExternalNotificationConfig.nagTimeout": {
    "label": "Nag Timeout",
    "description": "How long the notification lasts.",
    "unit": "s",
  },
  "ModuleConfig.ExternalNotificationConfig.useI2sAsBuzzer": {
    "label": "Use I2S As Buzzer",
    "description":
        "Enables devices with native I2S audio output to use the RTTTL over speaker like a buzzer. T-Watch S3 and T-Deck for example have this capability.",
  },
  "ModuleConfig.StoreForwardConfig.enabled": {
    "label": "Store and Forward Enabled",
    "description": "Enables the store and forward module.",
  },
  "ModuleConfig.StoreForwardConfig.heartbeat": {
    "label": "Send Heartbeat",
    "description": "Send a heartbeat to advertise the server's presence.",
  },
  "ModuleConfig.StoreForwardConfig.records": {"label": "Number of records"},
  "ModuleConfig.StoreForwardConfig.historyReturnMax": {
    "label": "History Return Max",
  },
  "ModuleConfig.StoreForwardConfig.historyReturnWindow": {
    "label": "History Return Window",
  },
  "ModuleConfig.StoreForwardConfig.isServer": {
    "label": "Server",
    "description":
        "Enable this device as a Store and Forward server. Requires an ESP32 device with PSRAM.",
  },
  "ModuleConfig.RangeTestConfig.enabled": {
    "label": "Range Test Enabled",
    "description": "Enable range test module",
  },
  "ModuleConfig.RangeTestConfig.sender": {
    "label": "Sender Interval",
    "description":
        "This device will send out range test messages on the selected interval.",
    "unit": "s",
  },
  "ModuleConfig.RangeTestConfig.save": {
    "label": "Save",
    "description":
        "Saves a CSV with the range test message details, currently only available on ESP32 devices with a web server.",
  },
  "ModuleConfig.RangeTestConfig.clearOnReboot": {"sinceFirmware": "2.7.11"},
  "ModuleConfig.TelemetryConfig.deviceUpdateInterval": {
    "label": "Device Metrics Interval",
    "description": "How often device metrics are sent over the mesh.",
    "unit": "s",
  },
  "ModuleConfig.TelemetryConfig.environmentUpdateInterval": {
    "label": "Environment Metrics Interval",
    "description": "How often environment metrics are sent over the mesh.",
    "unit": "s",
  },
  "ModuleConfig.TelemetryConfig.environmentMeasurementEnabled": {
    "label": "Environment Metrics Enabled",
    "description": "Collect environment measurements",
  },
  "ModuleConfig.TelemetryConfig.environmentScreenEnabled": {
    "label": "Show on device screen",
    "description": "Display environment measurements on device",
  },
  "ModuleConfig.TelemetryConfig.environmentDisplayFahrenheit": {
    "label": "Display Fahrenheit",
    "description": "Display environment in Fahrenheit",
  },
  "ModuleConfig.TelemetryConfig.airQualityEnabled": {
    "label": "Air Quality Metrics Enabled",
    "description": "Collect air quality metrics",
  },
  "ModuleConfig.TelemetryConfig.airQualityInterval": {
    "label": "Air Quality Metrics Interval",
    "description": "How often air quality metrics are sent over the mesh.",
    "unit": "s",
  },
  "ModuleConfig.TelemetryConfig.powerMeasurementEnabled": {
    "label": "Power Measurement Enabled",
    "description": "Collect power metrics",
  },
  "ModuleConfig.TelemetryConfig.powerUpdateInterval": {
    "label": "Power Metrics Interval",
    "description": "How often power metrics are sent over the mesh.",
    "unit": "s",
  },
  "ModuleConfig.TelemetryConfig.powerScreenEnabled": {
    "label": "Power Screen",
    "description": "Display power metrics on device",
  },
  "ModuleConfig.TelemetryConfig.deviceTelemetryEnabled": {
    "label": "Broadcast Device Metrics",
    "description":
        "Enable broadcasting device metrics to the mesh network. When disabled, metrics are only sent to connected clients.",
    "sinceFirmware": "2.7.13",
  },
  "ModuleConfig.TelemetryConfig.airQualityScreenEnabled": {
    "sinceFirmware": "2.7.18",
  },
  "ModuleConfig.CannedMessageConfig.rotary1Enabled": {
    "label": "Rotary 1",
    "description": "Enable rotary encoder",
  },
  "ModuleConfig.CannedMessageConfig.inputbrokerPinA": {
    "label": "Pin A",
    "description": "GPIO pin for rotary encoder A port.",
  },
  "ModuleConfig.CannedMessageConfig.inputbrokerPinB": {
    "label": "Pin B",
    "description": "GPIO pin for rotary encoder B port.",
  },
  "ModuleConfig.CannedMessageConfig.inputbrokerPinPress": {
    "label": "Press Pin",
    "description": "GPIO pin for rotary encoder Press port.",
  },
  "ModuleConfig.CannedMessageConfig.inputbrokerEventCw": {
    "label": "Clockwise Rotary Event",
    "description": "Input event for clockwise rotation",
  },
  "ModuleConfig.CannedMessageConfig.inputbrokerEventCcw": {
    "label": "Counter Clockwise Rotary Event",
    "description": "Input event for counter-clockwise rotation",
  },
  "ModuleConfig.CannedMessageConfig.inputbrokerEventPress": {
    "label": "Encoder Press Event",
    "description": "Input event for encoder press",
  },
  "ModuleConfig.CannedMessageConfig.updown1Enabled": {
    "label": "Up Down 1",
    "description": "Enable up/down/select input",
  },
  "ModuleConfig.CannedMessageConfig.enabled": {"deprecated": true},
  "ModuleConfig.CannedMessageConfig.allowInputSource": {"deprecated": true},
  "ModuleConfig.CannedMessageConfig.sendBell": {
    "label": "Send Bell",
    "description": "Send bell character with messages",
  },
  "ModuleConfig.AmbientLightingConfig.ledState": {
    "label": "LED State",
    "description": "The state of the LED (on/off)",
  },
  "ModuleConfig.AmbientLightingConfig.current": {
    "label": "Current",
    "description": "Drive current for the LED output.",
    "minimum": 0.0,
    "maximum": 31.0,
  },
  "ModuleConfig.AmbientLightingConfig.red": {
    "label": "Red",
    "description": "The red level of the ambient lighting LED.",
    "minimum": 0.0,
    "maximum": 255.0,
  },
  "ModuleConfig.AmbientLightingConfig.green": {
    "label": "Green",
    "description": "The green level of the ambient lighting LED.",
    "minimum": 0.0,
    "maximum": 255.0,
  },
  "ModuleConfig.AmbientLightingConfig.blue": {
    "label": "Blue",
    "description": "The blue level of the ambient lighting LED.",
    "minimum": 0.0,
    "maximum": 255.0,
  },
  "ModuleConfig.MeshBeaconConfig.broadcastMessage": {
    "label": "Message",
    "description": "Message for beacon broadcasts",
  },
  "ModuleConfig.MeshBeaconConfig.broadcastIntervalSecs": {
    "label": "Interval",
    "description": "How often a beacon is broadcast.",
    "unit": "s",
  },
  "ModuleConfig.statusmessage": {"sinceFirmware": "2.7.20"},
  "ModuleConfig.trafficManagement": {"sinceFirmware": "2.8.0"},
  "ModuleConfig.tak": {"sinceFirmware": "2.8.0"},
  "ModuleConfig.meshBeacon": {"sinceFirmware": "2.8.0"},
  "ModuleConfig.TAKConfig.team": {
    "label": "Team",
    "description": "TAK team color",
  },
  "ModuleConfig.TAKConfig.role": {
    "label": "Role",
    "description": "TAK member role",
  },
  "ChannelSettings.channelNum": {"deprecated": true},
  "User.macaddr": {"deprecated": true},
  "MeshPacket.delayed": {"deprecated": true},
};
