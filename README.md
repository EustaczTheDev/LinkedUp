# LinkedUp

Wireless file transfer between Android and Windows — no cables, no cloud, no accounts.
Uses Bluetooth + WiFi Direct (via Google's Nearby Connections API) to send files directly between devices.

---

## Features

- 📱↔️💻 Android ↔ Windows peer-to-peer transfer
- 📁 Any file type: images, videos, APKs, documents, archives
- 📊 Real-time progress with speed and ETA
- 🔍 Radar-style device discovery
- 📂 Auto-saves to `Downloads/LinkedUp/`

---

## Setup

### Prerequisites

- Flutter 3.19+ (stable)
- Android SDK 21+ (target: 34)
- Windows 10+ with Bluetooth support

### Install dependencies

```bash
flutter pub get
```

### Run on Android

```bash
flutter run -d <android-device-id>
```

### Run on Windows

```bash
flutter run -d windows
```

> **Note:** Nearby Connections is a Google Play Services API. Windows support via the `nearby_connections` plugin may require additional native implementation — see `windows/runner/` for hooks.

---

## Project structure

```
lib/
├── core/          # Constants, permissions, utils
├── models/        # Device, Transfer, FileItem
├── services/      # NearbyService, TransferService, FileService
├── providers/     # Riverpod state (devices, transfers)
└── ui/
    ├── screens/   # HomeScreen, DeviceScreen, TransfersScreen
    └── widgets/   # DeviceCard, TransferCard, RadarPulse, FileTypeIcon
```

---

## How it works

**Sender:**
1. Tap **Scan** → discovers nearby LinkedUp devices
2. Tap **Connect** → peer-to-peer handshake
3. Open device → **Send file** → picks file, sends metadata + payload

**Receiver:**
1. Tap **Be visible** → advertises presence
2. Accepts incoming connection automatically
3. Receives metadata → reassembles chunks → saves to `Downloads/LinkedUp/`
4. Tap **Open file** to launch with system default app

---

## Permissions (Android)

| Permission | Why |
|---|---|
| `BLUETOOTH_SCAN` / `ADVERTISE` / `CONNECT` | Nearby Connections discovery |
| `ACCESS_FINE_LOCATION` | Required by Nearby Connections |
| `NEARBY_WIFI_DEVICES` | WiFi Direct peer-to-peer |
| `READ_MEDIA_*` | Pick files to send |
| `WRITE_EXTERNAL_STORAGE` | Save received files (≤ Android 9) |

---

## Dependencies

| Package | Purpose |
|---|---|
| `nearby_connections` | BT + WiFi Direct discovery & transfer |
| `file_picker` | Pick any file type |
| `permission_handler` | Runtime permission requests |
| `flutter_riverpod` | State management |
| `path_provider` | Resolve save directories |
| `open_filex` | Open received files |
| `mime` | MIME type detection |
| `flutter_animate` | UI animations |
| `google_fonts` | Inter + Space Grotesk typography |
