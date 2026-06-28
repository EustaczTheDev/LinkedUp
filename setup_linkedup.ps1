$base = 'C:\dev\files'

Set-Content -Path "$base\lib\core\constants.dart" -Value @'
// lib/core/constants.dart

class AppConstants {
  // App identity
  static const String appName = 'LinkedUp';
  static const String serviceId = 'com.linkedup.transfer';

  // Transfer settings
  static const int chunkSize = 1024 * 64; // 64 KB per chunk
  static const int connectionTimeoutMs = 30000; // 30 seconds
  static const int discoveryTimeoutMs = 60000; // 60 seconds

  // Storage
  static const String receivedFolderName = 'LinkedUp';

  // UI
  static const Duration animationFast = Duration(milliseconds: 200);
  static const Duration animationMedium = Duration(milliseconds: 400);
  static const Duration animationSlow = Duration(milliseconds: 700);
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\core\permissions.dart" -Value @'
// lib/core/permissions.dart
import 'dart:io';
import 'package:permission_handler/permission_handler.dart';

class AppPermissions {
  /// Request all permissions needed for Nearby Connections
  static Future<bool> requestAll() async {
    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetooth,
        Permission.bluetoothScan,
        Permission.bluetoothAdvertise,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
        Permission.nearbyWifiDevices,
        Permission.storage,
      ].request();

      return statuses.values.every(
        (s) => s.isGranted || s.isLimited,
      );
    }

    if (Platform.isWindows) {
      // Windows handles BT/WiFi at system level; no runtime permissions needed
      return true;
    }

    return false;
  }

  /// Check if all critical permissions are granted
  static Future<bool> areGranted() async {
    if (Platform.isAndroid) {
      final results = await Future.wait([
        Permission.bluetoothScan.isGranted,
        Permission.bluetoothAdvertise.isGranted,
        Permission.locationWhenInUse.isGranted,
      ]);
      return results.every((g) => g);
    }
    return true;
  }

  /// Open system settings for manual permission grant
  static Future<void> openSettings() => openAppSettings();
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\core\utils.dart" -Value @'
// lib/core/utils.dart
import 'package:mime/mime.dart';

class AppUtils {
  /// Format bytes into human-readable string
  static String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  /// Get MIME type from file path
  static String getMimeType(String path) {
    return lookupMimeType(path) ?? 'application/octet-stream';
  }

  /// Get broad category from MIME type
  static FileCategory getFileCategory(String mimeType) {
    if (mimeType.startsWith('image/')) return FileCategory.image;
    if (mimeType.startsWith('video/')) return FileCategory.video;
    if (mimeType.startsWith('audio/')) return FileCategory.audio;
    if (mimeType.startsWith('text/')) return FileCategory.text;
    if (mimeType.contains('pdf')) return FileCategory.pdf;
    if (mimeType.contains('zip') ||
        mimeType.contains('rar') ||
        mimeType.contains('tar')) return FileCategory.archive;
    if (mimeType.contains('apk') ||
        mimeType.contains('android')) return FileCategory.apk;
    return FileCategory.other;
  }

  /// Format transfer speed
  static String formatSpeed(double bytesPerSecond) {
    return '${formatFileSize(bytesPerSecond.toInt())}/s';
  }

  /// Estimate remaining time
  static String formatEta(int remainingBytes, double bytesPerSecond) {
    if (bytesPerSecond <= 0) return '--';
    final seconds = remainingBytes / bytesPerSecond;
    if (seconds < 60) return '${seconds.toInt()}s left';
    final minutes = seconds / 60;
    return '${minutes.toStringAsFixed(1)}m left';
  }
}

enum FileCategory { image, video, audio, text, pdf, archive, apk, other }
'@ -Encoding UTF8

Set-Content -Path "$base\lib\main.dart" -Value @'
// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/transfers_screen.dart';
import 'ui/screens/info_screen.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const ProviderScope(child: LinkedUpApp()));
}

class LinkedUpApp extends StatelessWidget {
  const LinkedUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LinkedUp',
      theme: AppTheme.dark,
      debugShowCheckedModeBanner: false,
      home: const _RootShell(),
    );
  }
}

class _RootShell extends StatefulWidget {
  const _RootShell();

  @override
  State<_RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<_RootShell> {
  int _tab = 0;

  static const _screens = [
    HomeScreen(),
    TransfersScreen(),
    InfoScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.border, width: 1)),
        ),
        child: BottomNavigationBar(
          currentIndex: _tab,
          onTap: (i) => setState(() => _tab = i),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.radar_rounded),
              label: 'Urządzenia',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.swap_horiz_rounded),
              label: 'Transfery',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.info_outline_rounded),
              label: 'Jak używać',
            ),
          ],
        ),
      ),
    );
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\models\device.dart" -Value @'
// lib/models/device.dart

enum DeviceStatus { discovered, connecting, connected, disconnected }

enum DeviceType { phone, pc, tablet, unknown }

class Device {
  final String id;
  final String name;
  final DeviceType type;
  DeviceStatus status;
  DateTime? connectedAt;

  Device({
    required this.id,
    required this.name,
    this.type = DeviceType.unknown,
    this.status = DeviceStatus.discovered,
    this.connectedAt,
  });

  Device copyWith({
    String? id,
    String? name,
    DeviceType? type,
    DeviceStatus? status,
    DateTime? connectedAt,
  }) {
    return Device(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      status: status ?? this.status,
      connectedAt: connectedAt ?? this.connectedAt,
    );
  }

  /// Guess device type from name heuristics
  static DeviceType inferType(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('pc') ||
        lower.contains('desktop') ||
        lower.contains('windows') ||
        lower.contains('laptop')) {
      return DeviceType.pc;
    }
    if (lower.contains('tablet') || lower.contains('ipad')) {
      return DeviceType.tablet;
    }
    if (lower.contains('phone') ||
        lower.contains('android') ||
        lower.contains('pixel') ||
        lower.contains('samsung') ||
        lower.contains('galaxy')) {
      return DeviceType.phone;
    }
    return DeviceType.unknown;
  }

  @override
  bool operator ==(Object other) => other is Device && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\models\file_item.dart" -Value @'
// lib/models/file_item.dart
import '../core/utils.dart';

class FileItem {
  final String name;
  final int size;
  final String path;
  final String mimeType;
  final FileCategory category;

  FileItem({
    required this.name,
    required this.size,
    required this.path,
    required this.mimeType,
  }) : category = AppUtils.getFileCategory(mimeType);

  factory FileItem.fromPath(String path) {
    final name = path.split('/').last.split('\\').last;
    final mimeType = AppUtils.getMimeType(path);
    return FileItem(
      name: name,
      size: 0, // Size resolved separately
      path: path,
      mimeType: mimeType,
    );
  }

  FileItem copyWith({int? size}) {
    return FileItem(
      name: name,
      size: size ?? this.size,
      path: path,
      mimeType: mimeType,
    );
  }

  String get formattedSize => AppUtils.formatFileSize(size);
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\models\transfer.dart" -Value @'
// lib/models/transfer.dart
import 'file_item.dart';

enum TransferDirection { sending, receiving }

enum TransferStatus {
  queued,
  inProgress,
  completed,
  failed,
  cancelled,
}

class Transfer {
  final String id;
  final FileItem file;
  final String peerId;
  final String peerName;
  final TransferDirection direction;
  TransferStatus status;
  int bytesTransferred;
  double speedBytesPerSec;
  String? errorMessage;
  DateTime startedAt;
  DateTime? completedAt;
  String? savedPath; // Where the file was saved (receiver side)

  Transfer({
    required this.id,
    required this.file,
    required this.peerId,
    required this.peerName,
    required this.direction,
    this.status = TransferStatus.queued,
    this.bytesTransferred = 0,
    this.speedBytesPerSec = 0,
    this.errorMessage,
    this.savedPath,
    DateTime? startedAt,
    this.completedAt,
  }) : startedAt = startedAt ?? DateTime.now();

  double get progress {
    if (file.size == 0) return 0;
    return (bytesTransferred / file.size).clamp(0.0, 1.0);
  }

  int get progressPercent => (progress * 100).toInt();

  bool get isDone =>
      status == TransferStatus.completed ||
      status == TransferStatus.failed ||
      status == TransferStatus.cancelled;

  Duration get elapsed => (completedAt ?? DateTime.now()).difference(startedAt);

  Transfer copyWith({
    TransferStatus? status,
    int? bytesTransferred,
    double? speedBytesPerSec,
    String? errorMessage,
    DateTime? completedAt,
    String? savedPath,
  }) {
    return Transfer(
      id: id,
      file: file,
      peerId: peerId,
      peerName: peerName,
      direction: direction,
      status: status ?? this.status,
      bytesTransferred: bytesTransferred ?? this.bytesTransferred,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      errorMessage: errorMessage ?? this.errorMessage,
      savedPath: savedPath ?? this.savedPath,
      startedAt: startedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\providers\devices_provider.dart" -Value @'
// lib/providers/devices_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/device.dart';
import '../services/network_service.dart';

final networkServiceProvider = Provider<NetworkService>((ref) {
  final service = NetworkService();
  ref.onDispose(() => service.stop());
  return service;
});

class DevicesNotifier extends StateNotifier<List<Device>> {
  final NetworkService _network;

  DevicesNotifier(this._network) : super([]) {
    _network.onDeviceFound = _onFound;
    _network.onDeviceLost = _onLost;
    _network.onConnectionAccepted = _onConnectionAccepted;
  }

  bool _isActive = false;
  bool get isActive => _isActive;

  void _onFound(Device device) {
    final idx = state.indexWhere((d) => d.id == device.id);
    if (idx >= 0) return;
    state = [...state, device];
  }

  void _onLost(String id) {
    state = state.where((d) => d.id != id).toList();
  }

  void _onConnectionAccepted(String peerId, dynamic socket) {
    final idx = state.indexWhere((d) => d.id == peerId);
    if (idx >= 0) {
      final updated = List<Device>.from(state);
      updated[idx] = state[idx].copyWith(
        status: DeviceStatus.connected,
        connectedAt: DateTime.now(),
      );
      state = updated;
    } else {
      state = [
        ...state,
        Device(
          id: peerId,
          name: peerId,
          type: DeviceType.unknown,
          status: DeviceStatus.connected,
          connectedAt: DateTime.now(),
        ),
      ];
    }
  }

  Future<void> startDiscovery() async {
    await _network.start();
    _isActive = true;
  }

  Future<void> stopDiscovery() async {
    await _network.stop();
    _isActive = false;
    state = [];
  }

  Future<bool> connectTo(String deviceId) async {
    // Update status to connecting
    final idx = state.indexWhere((d) => d.id == deviceId);
    if (idx >= 0) {
      final updated = List<Device>.from(state);
      updated[idx] = state[idx].copyWith(status: DeviceStatus.connecting);
      state = updated;
    }

    final socket = await _network.connectTo(deviceId);
    if (socket == null) {
      // Reset to discovered
      final idx2 = state.indexWhere((d) => d.id == deviceId);
      if (idx2 >= 0) {
        final updated = List<Device>.from(state);
        updated[idx2] = state[idx2].copyWith(status: DeviceStatus.discovered);
        state = updated;
      }
      return false;
    }

    // Update to connected
    final idx3 = state.indexWhere((d) => d.id == deviceId);
    if (idx3 >= 0) {
      final updated = List<Device>.from(state);
      updated[idx3] = state[idx3].copyWith(
        status: DeviceStatus.connected,
        connectedAt: DateTime.now(),
      );
      state = updated;
    }
    return true;
  }

  List<Device> get connectedDevices =>
      state.where((d) => d.status == DeviceStatus.connected).toList();
}

final devicesProvider =
    StateNotifierProvider<DevicesNotifier, List<Device>>((ref) {
  final network = ref.watch(networkServiceProvider);
  return DevicesNotifier(network);
});
'@ -Encoding UTF8

Set-Content -Path "$base\lib\providers\transfers_provider.dart" -Value @'
// lib/providers/transfers_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/file_item.dart';
import '../models/transfer.dart';
import '../services/transfer_service.dart';
import '../services/network_service.dart';
import 'devices_provider.dart';

class TransfersNotifier extends StateNotifier<List<Transfer>> {
  late final TransferService _service;

  TransfersNotifier(NetworkService network) : super([]) {
    _service = TransferService(
      network: network,
      onUpdate: _onUpdate,
    );
  }

  void _onUpdate(Transfer transfer) {
    final idx = state.indexWhere((t) => t.id == transfer.id);
    if (idx >= 0) {
      final updated = List<Transfer>.from(state);
      updated[idx] = transfer;
      state = updated;
    } else {
      state = [transfer, ...state];
    }
  }

  Future<void> sendFile({
    required FileItem file,
    required String peerId,
    required String peerName,
  }) async {
    await _service.sendFile(file: file, peerId: peerId, peerName: peerName);
  }

  void cancelTransfer(String transferId) {
    _service.cancelTransfer(transferId);
  }

  void clearCompleted() {
    state = state.where((t) => !t.isDone).toList();
  }

  List<Transfer> get active =>
      state.where((t) => t.status == TransferStatus.inProgress).toList();

  List<Transfer> get history => state.where((t) => t.isDone).toList();
}

final transfersProvider =
    StateNotifierProvider<TransfersNotifier, List<Transfer>>((ref) {
  final network = ref.watch(networkServiceProvider);
  return TransfersNotifier(network);
});
'@ -Encoding UTF8

Set-Content -Path "$base\lib\services\file_service.dart" -Value @'
// lib/services/file_service.dart
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../core/constants.dart';
import '../core/utils.dart';
import '../models/file_item.dart';

class FileService {
  /// Open file picker and return selected files
  static Future<List<FileItem>> pickFiles({bool multiple = false}) async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: multiple,
      withData: false,
      withReadStream: false,
    );

    if (result == null || result.files.isEmpty) return [];

    return result.files
        .where((f) => f.path != null)
        .map((f) {
          final mimeType = AppUtils.getMimeType(f.path!);
          return FileItem(
            name: f.name,
            size: f.size,
            path: f.path!,
            mimeType: mimeType,
          );
        })
        .toList();
  }

  /// Get the directory where received files are saved
  static Future<Directory> getReceiveDirectory() async {
    Directory base;

    if (Platform.isAndroid) {
      // Save to Downloads/LinkedUp on Android
      base = Directory('/storage/emulated/0/Download/${AppConstants.receivedFolderName}');
    } else if (Platform.isWindows) {
      final docs = await getDownloadsDirectory();
      base = Directory('${docs!.path}\\${AppConstants.receivedFolderName}');
    } else {
      base = await getDownloadsDirectory() ??
          await getApplicationDocumentsDirectory();
    }

    if (!await base.exists()) {
      await base.create(recursive: true);
    }

    return base;
  }

  /// Generate a unique save path (avoids overwriting)
  static Future<String> getUniqueSavePath(String fileName) async {
    final dir = await getReceiveDirectory();
    String path = '${dir.path}${Platform.pathSeparator}$fileName';
    if (!File(path).existsSync()) return path;

    final dot = fileName.lastIndexOf('.');
    final name = dot >= 0 ? fileName.substring(0, dot) : fileName;
    final ext = dot >= 0 ? fileName.substring(dot) : '';

    int counter = 1;
    while (File(path).existsSync()) {
      path = '${dir.path}${Platform.pathSeparator}${name}_$counter$ext';
      counter++;
    }
    return path;
  }

  /// Open a file with the system default app
  static Future<void> openFile(String path) async {
    await OpenFilex.open(path);
  }

  /// Get file size in bytes
  static int getFileSize(String path) {
    return File(path).lengthSync();
  }

  /// Read file as bytes
  static Future<List<int>> readBytes(String path) async {
    return await File(path).readAsBytes();
  }

  /// Write bytes to a path
  static Future<void> writeBytes(String path, List<int> bytes) async {
    await File(path).writeAsBytes(bytes, flush: true);
  }

  /// Append bytes to a file (for chunk reassembly)
  static Future<void> appendBytes(String path, List<int> bytes) async {
    final file = File(path);
    final sink = file.openWrite(mode: FileMode.append);
    sink.add(bytes);
    await sink.flush();
    await sink.close();
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\services\nearby_service.dart" -Value @'
// lib/services/nearby_service.dart
import 'dart:io';

typedef OnDeviceFound = void Function(String id, String name);
typedef OnDeviceLost = void Function(String deviceId);
typedef OnConnectionResult = void Function(String deviceId, bool success);
typedef OnDisconnected = void Function(String deviceId);
typedef OnPayloadReceived = void Function(String deviceId, dynamic payload);
typedef OnPayloadProgress = void Function(String deviceId, dynamic update);

class NearbyService {
  bool _isAdvertising = false;
  bool _isDiscovering = false;

  bool get isAdvertising => _isAdvertising;
  bool get isDiscovering => _isDiscovering;

  bool get isSupported => Platform.isAndroid;

  Future<void> startAdvertising({
    required OnConnectionResult onConnectionResult,
    required OnPayloadReceived onPayloadReceived,
    required OnPayloadProgress onPayloadProgress,
    required OnDisconnected onDisconnected,
  }) async {
    if (!isSupported) {
      _isAdvertising = true;
      return;
    }
    await _startAdvertisingAndroid(
      onConnectionResult: onConnectionResult,
      onPayloadReceived: onPayloadReceived,
      onPayloadProgress: onPayloadProgress,
      onDisconnected: onDisconnected,
    );
    _isAdvertising = true;
  }

  Future<void> _startAdvertisingAndroid({
    required OnConnectionResult onConnectionResult,
    required OnPayloadReceived onPayloadReceived,
    required OnPayloadProgress onPayloadProgress,
    required OnDisconnected onDisconnected,
  }) async {
    // Android-only: nearby_connections implementation
    // Import is conditional to avoid Windows compile errors
  }

  Future<void> startDiscovery({
    required OnDeviceFound onFound,
    required OnDeviceLost onLost,
  }) async {
    if (!isSupported) {
      _isDiscovering = true;
      return;
    }
    _isDiscovering = true;
  }

  Future<void> connectTo({
    required String deviceId,
    required OnConnectionResult onConnectionResult,
    required OnPayloadReceived onPayloadReceived,
    required OnPayloadProgress onPayloadProgress,
    required OnDisconnected onDisconnected,
  }) async {
    if (!isSupported) return;
  }

  Future<void> sendBytes(String deviceId, List<int> bytes) async {
    if (!isSupported) return;
  }

  Future<int> sendFile(String deviceId, String filePath) async {
    if (!isSupported) return 0;
    return 0;
  }

  Future<void> disconnect(String deviceId) async {
    if (!isSupported) return;
  }

  Future<void> stopAdvertising() async {
    _isAdvertising = false;
  }

  Future<void> stopDiscovery() async {
    _isDiscovering = false;
  }

  Future<void> stopAll() async {
    _isAdvertising = false;
    _isDiscovering = false;
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\services\network_service.dart" -Value @'
// lib/services/network_service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../core/constants.dart';
import '../models/device.dart';

typedef OnDeviceFound = void Function(Device device);
typedef OnDeviceLost = void Function(String deviceId);
typedef OnConnectionAccepted = void Function(String deviceId, Socket socket);
typedef OnDataReceived = void Function(String deviceId, List<int> data);

class NetworkService {
  static const int udpPort = 41234;
  static const int tcpPort = 41235;
  static const Duration broadcastInterval = Duration(seconds: 2);
  static const Duration deviceTimeout = Duration(seconds: 6);

  RawDatagramSocket? _udpSocket;
  ServerSocket? _tcpServer;
  Timer? _broadcastTimer;
  Timer? _cleanupTimer;

  final Map<String, DateTime> _lastSeen = {};
  final Map<String, Socket> _connections = {};

  OnDeviceFound? onDeviceFound;
  OnDeviceLost? onDeviceLost;
  OnConnectionAccepted? onConnectionAccepted;
  OnDataReceived? onDataReceived;

  bool _isRunning = false;
  bool get isRunning => _isRunning;

  String? _localIp;
  String? get localIp => _localIp;

  String get deviceName => Platform.isWindows
      ? Platform.localHostname
      : Platform.localHostname;

  String get deviceType => Platform.isWindows ? 'pc' : 'phone';

  /// Start UDP discovery + TCP server
  Future<void> start() async {
    if (_isRunning) return;
    _localIp = await _getLocalIp();
    await _startUdpDiscovery();
    await _startTcpServer();
    _startBroadcasting();
    _startCleanup();
    _isRunning = true;
  }

  Future<void> stop() async {
    _broadcastTimer?.cancel();
    _cleanupTimer?.cancel();
    _udpSocket?.close();
    await _tcpServer?.close();
    for (final s in _connections.values) {
      await s.close();
    }
    _connections.clear();
    _lastSeen.clear();
    _isRunning = false;
  }

  Future<String?> _getLocalIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && addr.address.startsWith('192.168')) {
            return addr.address;
          }
        }
      }
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback) return addr.address;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _startUdpDiscovery() async {
    _udpSocket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      udpPort,
      reuseAddress: true,
      reusePort: !Platform.isWindows,
    );
    _udpSocket!.broadcastEnabled = true;

    _udpSocket!.listen((event) {
      if (event == RawSocketEvent.read) {
        final datagram = _udpSocket!.receive();
        if (datagram == null) return;
        try {
          final msg = json.decode(utf8.decode(datagram.data)) as Map<String, dynamic>;
          if (msg['service'] != AppConstants.serviceId) return;
          if (msg['ip'] == _localIp) return; // ignore self

          final id = msg['ip'] as String;
          final name = msg['name'] as String;
          final type = msg['type'] as String;

          final isNew = !_lastSeen.containsKey(id);
          _lastSeen[id] = DateTime.now();

          if (isNew) {
            final device = Device(
              id: id,
              name: name,
              type: type == 'pc' ? DeviceType.pc : DeviceType.phone,
              status: DeviceStatus.discovered,
            );
            onDeviceFound?.call(device);
          }
        } catch (_) {}
      }
    });
  }

  Future<void> _startTcpServer() async {
    _tcpServer = await ServerSocket.bind(InternetAddress.anyIPv4, tcpPort);
    _tcpServer!.listen((socket) {
      final peerId = socket.remoteAddress.address;
      _connections[peerId] = socket;
      onConnectionAccepted?.call(peerId, socket);

      socket.listen(
        (data) => onDataReceived?.call(peerId, data),
        onDone: () {
          _connections.remove(peerId);
          onDeviceLost?.call(peerId);
        },
        onError: (_) {
          _connections.remove(peerId);
        },
      );
    });
  }

  void _startBroadcasting() {
    _broadcastTimer = Timer.periodic(broadcastInterval, (_) => _sendBroadcast());
    _sendBroadcast();
  }

  void _sendBroadcast() {
    if (_udpSocket == null || _localIp == null) return;
    final msg = json.encode({
      'service': AppConstants.serviceId,
      'name': deviceName,
      'type': deviceType,
      'ip': _localIp,
      'tcpPort': tcpPort,
    });
    try {
      _udpSocket!.send(
        utf8.encode(msg),
        InternetAddress('255.255.255.255'),
        udpPort,
      );
    } catch (_) {}
  }

  void _startCleanup() {
    _cleanupTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      final now = DateTime.now();
      final lost = <String>[];
      _lastSeen.forEach((id, last) {
        if (now.difference(last) > deviceTimeout) lost.add(id);
      });
      for (final id in lost) {
        _lastSeen.remove(id);
        onDeviceLost?.call(id);
      }
    });
  }

  /// Connect to a peer via TCP
  Future<Socket?> connectTo(String ip) async {
    try {
      final socket = await Socket.connect(ip, tcpPort,
          timeout: const Duration(seconds: 10));
      _connections[ip] = socket;

      socket.listen(
        (data) => onDataReceived?.call(ip, data),
        onDone: () {
          _connections.remove(ip);
          onDeviceLost?.call(ip);
        },
        onError: (_) => _connections.remove(ip),
      );

      return socket;
    } catch (e) {
      return null;
    }
  }

  /// Send raw bytes to a connected peer
  Future<void> sendBytes(String peerId, List<int> data) async {
    final socket = _connections[peerId];
    if (socket == null) return;
    socket.add(data);
    await socket.flush();
  }

  bool isConnected(String peerId) => _connections.containsKey(peerId);
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\services\transfer_service.dart" -Value @'
// lib/services/transfer_service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import '../models/file_item.dart';
import '../models/transfer.dart';
import 'network_service.dart';
import 'file_service.dart';

typedef OnTransferUpdate = void Function(Transfer transfer);

/// Protocol:
/// [4 bytes: header length][header JSON][N bytes: file data]
/// Header: { transferId, fileName, fileSize, mimeType, type: 'file' }

class TransferService {
  final NetworkService _network;
  final OnTransferUpdate onUpdate;

  final Map<String, Transfer> _transfers = {};

  // Receive state per peer
  final Map<String, _ReceiveState> _receiveStates = {};

  TransferService({required NetworkService network, required this.onUpdate})
      : _network = network {
    _network.onDataReceived = _handleData;
  }

  Map<String, Transfer> get transfers => Map.unmodifiable(_transfers);

  void _handleData(String peerId, List<int> data) {
    final state = _receiveStates.putIfAbsent(peerId, () => _ReceiveState());
    state.buffer.addAll(data);
    _processBuffer(peerId, state);
  }

  void _processBuffer(String peerId, _ReceiveState state) {
    while (true) {
      if (state.phase == _Phase.header) {
        if (state.buffer.length < 4) break;
        final headerLen = ByteData.sublistView(
                Uint8List.fromList(state.buffer.sublist(0, 4)))
            .getUint32(0, Endian.big);
        if (state.buffer.length < 4 + headerLen) break;

        final headerBytes = state.buffer.sublist(4, 4 + headerLen);
        state.buffer.removeRange(0, 4 + headerLen);

        try {
          final header =
              json.decode(utf8.decode(headerBytes)) as Map<String, dynamic>;
          state.transferId = header['transferId'];
          state.fileName = header['fileName'];
          state.fileSize = header['fileSize'];
          state.mimeType = header['mimeType'];
          state.peerName = header['senderName'] ?? peerId;
          state.received = 0;
          state.phase = _Phase.body;
          state.startTime = DateTime.now();

          // Create transfer record
          final fileItem = FileItem(
            name: state.fileName!,
            size: state.fileSize!,
            path: '',
            mimeType: state.mimeType!,
          );
          final transfer = Transfer(
            id: state.transferId!,
            file: fileItem,
            peerId: peerId,
            peerName: state.peerName!,
            direction: TransferDirection.receiving,
            status: TransferStatus.inProgress,
          );
          _transfers[state.transferId!] = transfer;
          onUpdate(transfer);

          // Prepare save path
          FileService.getUniqueSavePath(state.fileName!).then((path) {
            state.savePath = path;
            state.sink = File(path).openWrite();
          });
        } catch (_) {
          state.reset();
        }
      } else if (state.phase == _Phase.body) {
        if (state.buffer.isEmpty) break;
        if (state.sink == null) break; // waiting for file open

        final remaining = state.fileSize! - state.received;
        final chunk = state.buffer.length > remaining
            ? state.buffer.sublist(0, remaining)
            : List<int>.from(state.buffer);

        state.sink!.add(chunk);
        state.received += chunk.length;
        state.buffer.removeRange(0, chunk.length);

        // Update progress
        final elapsed =
            DateTime.now().difference(state.startTime!).inMilliseconds;
        final speed =
            elapsed > 0 ? (state.received / elapsed) * 1000.0 : 0.0;

        final existing = _transfers[state.transferId!];
        if (existing != null) {
          _transfers[state.transferId!] = existing.copyWith(
            bytesTransferred: state.received,
            speedBytesPerSec: speed,
          );
          onUpdate(_transfers[state.transferId!]!);
        }

        if (state.received >= state.fileSize!) {
          // Done
          state.sink!.flush().then((_) => state.sink!.close());
          final done = _transfers[state.transferId!];
          if (done != null) {
            _transfers[state.transferId!] = done.copyWith(
              status: TransferStatus.completed,
              bytesTransferred: state.fileSize!,
              completedAt: DateTime.now(),
              savedPath: state.savePath,
            );
            onUpdate(_transfers[state.transferId!]!);
          }
          state.reset();
        }
      }
    }
  }

  Future<void> sendFile({
    required FileItem file,
    required String peerId,
    required String peerName,
  }) async {
    final transferId = '${DateTime.now().millisecondsSinceEpoch}_${file.name}';

    final transfer = Transfer(
      id: transferId,
      file: file,
      peerId: peerId,
      peerName: peerName,
      direction: TransferDirection.sending,
      status: TransferStatus.inProgress,
    );
    _transfers[transferId] = transfer;
    onUpdate(transfer);

    try {
      // Build header
      final header = json.encode({
        'transferId': transferId,
        'fileName': file.name,
        'fileSize': file.size,
        'mimeType': file.mimeType,
        'senderName': _network.deviceName,
      });
      final headerBytes = utf8.encode(header);
      final lenBytes = ByteData(4);
      lenBytes.setUint32(0, headerBytes.length, Endian.big);

      await _network.sendBytes(peerId, lenBytes.buffer.asUint8List());
      await _network.sendBytes(peerId, headerBytes);

      // Send file in chunks
      final fileObj = File(file.path);
      final fileSize = file.size;
      int sent = 0;
      final startTime = DateTime.now();

      final stream = fileObj.openRead();
      await for (final chunk in stream) {
        await _network.sendBytes(peerId, chunk);
        sent += chunk.length;

        final elapsed =
            DateTime.now().difference(startTime).inMilliseconds;
        final speed = elapsed > 0 ? (sent / elapsed) * 1000.0 : 0.0;

        _transfers[transferId] = transfer.copyWith(
          bytesTransferred: sent,
          speedBytesPerSec: speed,
        );
        onUpdate(_transfers[transferId]!);
      }

      _transfers[transferId] = transfer.copyWith(
        status: TransferStatus.completed,
        bytesTransferred: fileSize,
        completedAt: DateTime.now(),
      );
      onUpdate(_transfers[transferId]!);
    } catch (e) {
      _transfers[transferId] = transfer.copyWith(
        status: TransferStatus.failed,
        errorMessage: e.toString(),
        completedAt: DateTime.now(),
      );
      onUpdate(_transfers[transferId]!);
    }
  }

  void cancelTransfer(String transferId) {
    final t = _transfers[transferId];
    if (t != null && !t.isDone) {
      _transfers[transferId] = t.copyWith(
        status: TransferStatus.cancelled,
        completedAt: DateTime.now(),
      );
      onUpdate(_transfers[transferId]!);
    }
  }
}

enum _Phase { header, body }

class _ReceiveState {
  _Phase phase = _Phase.header;
  List<int> buffer = [];
  String? transferId;
  String? fileName;
  int? fileSize;
  String? mimeType;
  String? peerName;
  String? savePath;
  IOSink? sink;
  int received = 0;
  DateTime? startTime;

  void reset() {
    phase = _Phase.header;
    transferId = null;
    fileName = null;
    fileSize = null;
    mimeType = null;
    peerName = null;
    savePath = null;
    sink = null;
    received = 0;
    startTime = null;
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\ui\screens\device_screen.dart" -Value @'
// lib/ui/screens/device_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/device.dart';
import '../../models/file_item.dart';
import '../../providers/transfers_provider.dart';
import '../../services/file_service.dart';
import '../theme.dart';
import '../widgets/transfer_card.dart';
import 'package:open_filex/open_filex.dart';

class DeviceScreen extends ConsumerStatefulWidget {
  final Device device;
  const DeviceScreen({super.key, required this.device});

  @override
  ConsumerState<DeviceScreen> createState() => _DeviceScreenState();
}

class _DeviceScreenState extends ConsumerState<DeviceScreen> {
  Future<void> _sendFile() async {
    final files = await FileService.pickFiles(multiple: false);
    if (files.isEmpty) return;

    final file = files.first;
    // Resolve actual file size
    final size = FileService.getFileSize(file.path);
    final fileWithSize = file.copyWith(size: size);

    await ref.read(transfersProvider.notifier).sendFile(
          file: fileWithSize,
          peerId: widget.device.id,
          peerName: widget.device.name,
        );
  }

  Future<void> _sendMultiple() async {
    final files = await FileService.pickFiles(multiple: true);
    if (files.isEmpty) return;

    for (final file in files) {
      final size = FileService.getFileSize(file.path);
      final fileWithSize = file.copyWith(size: size);
      await ref.read(transfersProvider.notifier).sendFile(
            file: fileWithSize,
            peerId: widget.device.id,
            peerName: widget.device.name,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final allTransfers = ref.watch(transfersProvider);
    final peerTransfers = allTransfers
        .where((t) => t.peerId == widget.device.id)
        .toList();
    final active = peerTransfers.where((t) => !t.isDone).toList();
    final history = peerTransfers.where((t) => t.isDone).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.device.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert_rounded),
            onPressed: () {},
          ),
        ],
      ),
      body: Column(
        children: [
          // Device info header
          Container(
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: AppTheme.accent.withOpacity(0.3), width: 1),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.accent.withOpacity(0.06),
                  blurRadius: 24,
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppTheme.accentDim,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.devices_rounded,
                      color: AppTheme.accent, size: 26),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.device.name,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: AppTheme.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text('Connected',
                              style: TextStyle(
                                  color: AppTheme.success, fontSize: 13)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 300.ms).slideY(begin: -0.05),

          // Send buttons
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: _SendButton(
                    label: 'Send file',
                    icon: Icons.upload_file_rounded,
                    onTap: _sendFile,
                    primary: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SendButton(
                    label: 'Send multiple',
                    icon: Icons.folder_copy_rounded,
                    onTap: _sendMultiple,
                    primary: false,
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 100.ms, duration: 300.ms),

          const SizedBox(height: 24),

          // Transfers section
          Expanded(
            child: DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  TabBar(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    tabs: [
                      Tab(text: 'Active (${active.length})'),
                      Tab(text: 'History (${history.length})'),
                    ],
                    labelColor: AppTheme.accent,
                    unselectedLabelColor: AppTheme.textSecondary,
                    indicatorColor: AppTheme.accent,
                    dividerColor: AppTheme.border,
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _TransferList(
                          transfers: active,
                          emptyMessage: 'No active transfers',
                          emptyIcon: Icons.sync_rounded,
                        ),
                        _TransferList(
                          transfers: history,
                          emptyMessage: 'No transfers yet',
                          emptyIcon: Icons.history_rounded,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  const _SendButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: primary ? AppTheme.accent : AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: primary ? AppTheme.accent : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 18,
                color: primary ? AppTheme.bg : AppTheme.textSecondary),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: primary ? AppTheme.bg : AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransferList extends StatelessWidget {
  final List transfers;
  final String emptyMessage;
  final IconData emptyIcon;

  const _TransferList({
    required this.transfers,
    required this.emptyMessage,
    required this.emptyIcon,
  });

  @override
  Widget build(BuildContext context) {
    if (transfers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(emptyIcon,
                size: 40,
                color: AppTheme.textSecondary.withOpacity(0.3)),
            const SizedBox(height: 12),
            Text(emptyMessage,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .copyWith(color: AppTheme.textSecondary)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: transfers.length,
      itemBuilder: (_, i) => TransferCard(
        transfer: transfers[i],
        onOpen: transfers[i].savedPath != null
            ? () => OpenFilex.open(transfers[i].savedPath!)
            : null,
      ).animate().fadeIn(
            delay: Duration(milliseconds: i * 60),
            duration: 250.ms,
          ),
    );
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\ui\screens\home_screen.dart" -Value @'
// lib/ui/screens/home_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../models/device.dart';
import '../../providers/devices_provider.dart';
import '../theme.dart';
import '../widgets/device_card.dart';
import '../widgets/radar_pulse.dart';
import 'device_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _isActive = false;
  String _statusMessage = '';

  Future<void> _requestPermissions() async {
    if (!Platform.isAndroid) return;
    try {
      await Permission.locationWhenInUse.request();
    } catch (_) {}
    try {
      await Permission.nearbyWifiDevices.request();
    } catch (_) {}
  }

  Future<void> _toggleDiscovery() async {
    if (!_isActive) {
      setState(() => _statusMessage = 'Requesting permissions...');
      await _requestPermissions();
    }

    setState(() => _statusMessage = 'Starting...');

    try {
      final notifier = ref.read(devicesProvider.notifier);
      if (_isActive) {
        await notifier.stopDiscovery();
        setState(() {
          _isActive = false;
          _statusMessage = '';
        });
      } else {
        await notifier.startDiscovery();
        setState(() {
          _isActive = true;
          _statusMessage = '';
        });
      }
    } catch (e) {
      setState(() {
        _statusMessage = 'Error: $e';
        _isActive = false;
      });
    }
  }

  Future<void> _connectTo(Device device) async {
    final success = await ref.read(devicesProvider.notifier).connectTo(device.id);
    if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not connect. Make sure both devices are on the same WiFi.'),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  void _openDevice(Device device) {
    if (device.status != DeviceStatus.connected) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DeviceScreen(device: device)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final devices = ref.watch(devicesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppTheme.accent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: const Icon(Icons.link_rounded, color: AppTheme.bg, size: 16),
            ),
            const SizedBox(width: 10),
            const Text('LinkedUp'),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                RadarPulse(active: _isActive, size: 180),
                const SizedBox(height: 20),
                Text(
                  _isActive ? 'Scanning...' : 'Inactive',
                  style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                        color: _isActive ? AppTheme.accent : AppTheme.textSecondary,
                      ),
                ),
                if (_statusMessage.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    _statusMessage,
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                          color: AppTheme.warning,
                        ),
                    textAlign: TextAlign.center,
                  ),
                ],
                if (_isActive && _statusMessage.isEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Make sure both devices are on the same WiFi',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GestureDetector(
              onTap: _toggleDiscovery,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: _isActive ? AppTheme.accentDim : AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _isActive ? AppTheme.accent : AppTheme.border,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _isActive ? Icons.stop_rounded : Icons.radar_rounded,
                      color: _isActive ? AppTheme.accent : AppTheme.textSecondary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _isActive ? 'Stop' : 'Find Devices',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: _isActive ? AppTheme.accent : AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 24),

          Expanded(
            child: devices.isEmpty
                ? _EmptyState(active: _isActive)
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: devices.length,
                    itemBuilder: (_, i) => DeviceCard(
                      device: devices[i],
                      onConnect: () => _connectTo(devices[i]),
                      onTap: () => _openDevice(devices[i]),
                    ).animate().fadeIn(
                          delay: Duration(milliseconds: i * 80),
                          duration: 300.ms,
                        ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool active;
  const _EmptyState({required this.active});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            active ? Icons.search_rounded : Icons.devices_rounded,
            size: 48,
            color: AppTheme.textSecondary.withOpacity(0.4),
          ),
          const SizedBox(height: 16),
          Text(
            active ? 'Looking for devices...' : 'No devices',
            style: Theme.of(context).textTheme.titleMedium!.copyWith(
                  color: AppTheme.textSecondary,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            active
                ? 'Open LinkedUp on the other device'
                : 'Press "Find Devices" to start',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\ui\screens\info_screen.dart" -Value @'
// lib/ui/screens/info_screen.dart
import 'package:flutter/material.dart';
import '../theme.dart';

class InfoScreen extends StatelessWidget {
  const InfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('How to use')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _Section(
            icon: Icons.wifi_rounded,
            title: 'Requirements',
            color: AppTheme.accent,
            items: const [
              'Both devices must be on the same WiFi network',
              'Phone hotspot to laptop also works',
              'No internet needed - everything is local',
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            icon: Icons.play_circle_rounded,
            title: 'How to send a file',
            color: AppTheme.success,
            items: const [
              '1. Open LinkedUp on both devices',
              '2. Press "Find Devices" on both',
              '3. Wait for devices to appear',
              '4. Press "Connect" on the device you want',
              '5. Open the device and press "Send File"',
              '6. Pick a file - it will be sent automatically',
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            icon: Icons.download_rounded,
            title: 'Where are received files saved',
            color: const Color(0xFFAB47BC),
            items: const [
              'Android: Downloads/LinkedUp/',
              'Windows: Downloads\\LinkedUp\\',
              'Press "Open file" after transfer completes',
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            icon: Icons.warning_rounded,
            title: 'What to avoid',
            color: AppTheme.warning,
            items: const [
              'Do not turn off WiFi during transfer',
              'Do not close the app while sending',
              'Avoid very large files on weak WiFi',
              'Do not use VPN - it blocks local network',
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            icon: Icons.speed_rounded,
            title: 'Transfer speed',
            color: AppTheme.accent,
            items: const [
              'WiFi 5GHz: up to ~50 MB/s',
              'WiFi 2.4GHz: up to ~10 MB/s',
              'Hotspot: depends on phone, usually ~5-20 MB/s',
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            icon: Icons.bug_report_rounded,
            title: 'Connection problems?',
            color: AppTheme.error,
            items: const [
              'Check that both devices are on the same network',
              'Try pressing "Find Devices" again',
              'Check if firewall is blocking ports 41234-41235',
              'On Windows: allow access when firewall popup appears',
              'Restart the app on both devices',
            ],
          ),
          const SizedBox(height: 32),
          Center(
            child: Text('LinkedUp v1.0',
                style: Theme.of(context).textTheme.labelSmall),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text('File transfer without cloud or cables',
                style: Theme.of(context).textTheme.bodyMedium),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final List<String> items;

  const _Section({
    required this.icon,
    required this.title,
    required this.color,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 12),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 14),
          ...items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.only(top: 6, right: 10),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Expanded(
                      child: Text(item,
                          style: Theme.of(context).textTheme.bodyLarge),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\ui\screens\transfers_screen.dart" -Value @'
// lib/ui/screens/transfers_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import '../../models/transfer.dart';
import '../../providers/transfers_provider.dart';
import '../theme.dart';
import '../widgets/transfer_card.dart';

class TransfersScreen extends ConsumerWidget {
  const TransfersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transfers = ref.watch(transfersProvider);
    final active = transfers.where((t) => !t.isDone).toList();
    final history = transfers.where((t) => t.isDone).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transfers'),
        actions: [
          if (history.isNotEmpty)
            TextButton(
              onPressed: () =>
                  ref.read(transfersProvider.notifier).clearCompleted(),
              child: const Text(
                'Clear done',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              ),
            ),
        ],
      ),
      body: transfers.isEmpty
          ? _EmptyTransfers()
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (active.isNotEmpty) ...[
                  _SectionLabel('Active', count: active.length),
                  const SizedBox(height: 8),
                  ...active.map((t) => TransferCard(
                        transfer: t,
                        onCancel: () => ref
                            .read(transfersProvider.notifier)
                            .cancelTransfer(t.id),
                      ).animate().fadeIn(duration: 250.ms)),
                  const SizedBox(height: 20),
                ],
                if (history.isNotEmpty) ...[
                  _SectionLabel('Completed', count: history.length),
                  const SizedBox(height: 8),
                  ...history.asMap().entries.map(
                        (e) => TransferCard(
                          transfer: e.value,
                          onOpen: e.value.savedPath != null
                              ? () => OpenFilex.open(e.value.savedPath!)
                              : null,
                        ).animate().fadeIn(
                              delay: Duration(milliseconds: e.key * 50),
                              duration: 250.ms,
                            ),
                      ),
                ],
              ],
            ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  final int count;

  const _SectionLabel(this.label, {required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall!.copyWith(
                color: AppTheme.textSecondary,
              ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: AppTheme.surfaceUp,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _EmptyTransfers extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.swap_horiz_rounded,
            size: 52,
            color: AppTheme.textSecondary.withOpacity(0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'No transfers yet',
            style: Theme.of(context)
                .textTheme
                .titleMedium!
                .copyWith(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 8),
          Text(
            'Connect to a device and send your first file',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\ui\theme.dart" -Value @'
// lib/ui/theme.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Palette
  static const Color bg = Color(0xFF0A0E1A);       // Deep navy-black
  static const Color surface = Color(0xFF111827);   // Card surface
  static const Color surfaceUp = Color(0xFF1C2437); // Elevated surface
  static const Color accent = Color(0xFF00D4FF);    // Electric cyan
  static const Color accentDim = Color(0xFF0A4A5C); // Muted accent
  static const Color success = Color(0xFF00E676);   // Signal green
  static const Color warning = Color(0xFFFFB300);   // Amber
  static const Color error = Color(0xFFFF5252);     // Red
  static const Color textPrimary = Color(0xFFE8EAF0);
  static const Color textSecondary = Color(0xFF6B7A99);
  static const Color border = Color(0xFF1E2D45);

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(
          primary: accent,
          secondary: success,
          surface: surface,
          error: error,
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).copyWith(
          displayLarge: GoogleFonts.spaceGrotesk(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            letterSpacing: -0.5,
          ),
          displayMedium: GoogleFonts.spaceGrotesk(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: textPrimary,
          ),
          titleLarge: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: textPrimary,
          ),
          titleMedium: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: textPrimary,
          ),
          bodyLarge: GoogleFonts.inter(
            fontSize: 14,
            color: textPrimary,
          ),
          bodyMedium: GoogleFonts.inter(
            fontSize: 13,
            color: textSecondary,
          ),
          labelSmall: GoogleFonts.jetBrainsMono(
            fontSize: 11,
            color: textSecondary,
            letterSpacing: 0.8,
          ),
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: border, width: 1),
          ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: bg,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: GoogleFonts.spaceGrotesk(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
          iconTheme: const IconThemeData(color: textPrimary),
        ),
        iconTheme: const IconThemeData(color: textSecondary),
        dividerTheme: const DividerThemeData(
          color: border,
          thickness: 1,
          space: 0,
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: surface,
          selectedItemColor: accent,
          unselectedItemColor: textSecondary,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
        ),
      );
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\ui\widgets\device_card.dart" -Value @'
// lib/ui/widgets/device_card.dart
import 'package:flutter/material.dart';
import '../../models/device.dart';
import '../theme.dart';

class DeviceCard extends StatelessWidget {
  final Device device;
  final VoidCallback? onConnect;
  final VoidCallback? onTap;

  const DeviceCard({
    super.key,
    required this.device,
    this.onConnect,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isConnected = device.status == DeviceStatus.connected;
    final isConnecting = device.status == DeviceStatus.connecting;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isConnected ? AppTheme.accent.withOpacity(0.5) : AppTheme.border,
            width: 1,
          ),
          boxShadow: isConnected
              ? [BoxShadow(color: AppTheme.accent.withOpacity(0.08), blurRadius: 16)]
              : null,
        ),
        child: Row(
          children: [
            _DeviceAvatar(device: device),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(device.name, style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  _StatusChip(status: device.status),
                ],
              ),
            ),
            if (!isConnected && !isConnecting)
              _ConnectButton(onConnect: onConnect)
            else if (isConnecting)
              const _ConnectingIndicator()
            else
              const Icon(Icons.chevron_right_rounded, color: AppTheme.accent),
          ],
        ),
      ),
    );
  }
}

class _DeviceAvatar extends StatelessWidget {
  final Device device;
  const _DeviceAvatar({required this.device});

  IconData _getIcon() {
    switch (device.type) {
      case DeviceType.pc: return Icons.computer_rounded;
      case DeviceType.tablet: return Icons.tablet_rounded;
      case DeviceType.phone: return Icons.smartphone_rounded;
      default: return Icons.devices_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = device.status == DeviceStatus.connected;
    return Stack(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppTheme.accentDim,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(_getIcon(), color: AppTheme.accent, size: 22),
        ),
        if (isConnected)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: AppTheme.success,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.surface, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final DeviceStatus status;
  const _StatusChip({required this.status});

  String _getLabel() {
    switch (status) {
      case DeviceStatus.connected: return 'Connected';
      case DeviceStatus.connecting: return 'Connecting…';
      case DeviceStatus.discovered: return 'Available';
      case DeviceStatus.disconnected: return 'Disconnected';
    }
  }

  Color _getColor() {
    switch (status) {
      case DeviceStatus.connected: return AppTheme.success;
      case DeviceStatus.connecting: return AppTheme.warning;
      case DeviceStatus.discovered: return AppTheme.textSecondary;
      case DeviceStatus.disconnected: return AppTheme.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _getColor();
    return Row(
      children: [
        Container(width: 5, height: 5, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(_getLabel(), style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: color, fontSize: 12)),
      ],
    );
  }
}

class _ConnectButton extends StatelessWidget {
  final VoidCallback? onConnect;
  const _ConnectButton({this.onConnect});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onConnect,
      style: TextButton.styleFrom(
        foregroundColor: AppTheme.accent,
        backgroundColor: AppTheme.accentDim,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: const Text('Connect', style: TextStyle(fontSize: 13)),
    );
  }
}

class _ConnectingIndicator extends StatelessWidget {
  const _ConnectingIndicator();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(AppTheme.accent)),
    );
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\ui\widgets\file_type_icon.dart" -Value @'
// lib/ui/widgets/file_type_icon.dart
import 'package:flutter/material.dart';
import '../../core/utils.dart';
import '../theme.dart';

class FileTypeIcon extends StatelessWidget {
  final String mimeType;
  final double size;

  const FileTypeIcon({super.key, required this.mimeType, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final category = AppUtils.getFileCategory(mimeType);
    final icon = _getIcon(category);
    final color = _getColor(category);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.25), width: 1),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }

  IconData _getIcon(FileCategory category) {
    switch (category) {
      case FileCategory.image: return Icons.image_rounded;
      case FileCategory.video: return Icons.videocam_rounded;
      case FileCategory.audio: return Icons.music_note_rounded;
      case FileCategory.text: return Icons.article_rounded;
      case FileCategory.pdf: return Icons.picture_as_pdf_rounded;
      case FileCategory.archive: return Icons.folder_zip_rounded;
      case FileCategory.apk: return Icons.android_rounded;
      default: return Icons.insert_drive_file_rounded;
    }
  }

  Color _getColor(FileCategory category) {
    switch (category) {
      case FileCategory.image: return AppTheme.accent;
      case FileCategory.video: return const Color(0xFFAB47BC);
      case FileCategory.audio: return const Color(0xFF26C6DA);
      case FileCategory.pdf: return AppTheme.error;
      case FileCategory.archive: return AppTheme.warning;
      case FileCategory.apk: return AppTheme.success;
      default: return AppTheme.textSecondary;
    }
  }
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\ui\widgets\radar_pulse.dart" -Value @'
// lib/ui/widgets/radar_pulse.dart
import 'dart:math';
import 'package:flutter/material.dart';
import '../theme.dart';

/// Animated radar-style pulse — shown while scanning for devices
class RadarPulse extends StatefulWidget {
  final bool active;
  final double size;

  const RadarPulse({super.key, required this.active, this.size = 200});

  @override
  State<RadarPulse> createState() => _RadarPulseState();
}

class _RadarPulseState extends State<RadarPulse>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _anim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
    );
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(RadarPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.active) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (_, __) => CustomPaint(
          painter: _RadarPainter(
            progress: _anim.value,
            active: widget.active,
          ),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final double progress;
  final bool active;

  _RadarPainter({required this.progress, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;

    // Static rings
    for (int i = 1; i <= 3; i++) {
      final paint = Paint()
        ..color = AppTheme.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      canvas.drawCircle(center, maxRadius * i / 3, paint);
    }

    // Center dot
    canvas.drawCircle(
      center,
      6,
      Paint()..color = AppTheme.accent,
    );

    if (!active) return;

    // Expanding pulse ring
    final pulseRadius = maxRadius * progress;
    final alpha = (1.0 - progress);
    final pulsePaint = Paint()
      ..color = AppTheme.accent.withOpacity(alpha * 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(center, pulseRadius, pulsePaint);

    // Sweep line
    final sweepAngle = progress * 2 * pi;
    final sweepEnd = Offset(
      center.dx + maxRadius * cos(sweepAngle - pi / 2),
      center.dy + maxRadius * sin(sweepAngle - pi / 2),
    );
    canvas.drawLine(
      center,
      sweepEnd,
      Paint()
        ..color = AppTheme.accent.withOpacity(0.5)
        ..strokeWidth = 1.5,
    );

    // Gradient sweep fill
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: sweepAngle - pi / 2 - 0.8,
        endAngle: sweepAngle - pi / 2,
        colors: [
          AppTheme.accent.withOpacity(0),
          AppTheme.accent.withOpacity(0.15),
        ],
        transform: GradientRotation(sweepAngle - pi / 2 - 0.8),
      ).createShader(Rect.fromCircle(center: center, radius: maxRadius))
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: maxRadius),
        sweepAngle - pi / 2 - 0.8,
        0.8,
        false,
      )
      ..close();
    canvas.drawPath(path, sweepPaint);
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.progress != progress || old.active != active;
}
'@ -Encoding UTF8

Set-Content -Path "$base\lib\ui\widgets\transfer_card.dart" -Value @'
// lib/ui/widgets/transfer_card.dart
import 'package:flutter/material.dart';
import '../../core/utils.dart';
import '../../models/transfer.dart';
import '../theme.dart';
import 'file_type_icon.dart';

class TransferCard extends StatelessWidget {
  final Transfer transfer;
  final VoidCallback? onOpen;
  final VoidCallback? onCancel;

  const TransferCard({super.key, required this.transfer, this.onOpen, this.onCancel});

  @override
  Widget build(BuildContext context) {
    final isActive = transfer.status == TransferStatus.inProgress;
    final isSending = transfer.direction == TransferDirection.sending;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FileTypeIcon(mimeType: transfer.file.mimeType, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(transfer.file.name, style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          isSending ? Icons.upload_rounded : Icons.download_rounded,
                          size: 12,
                          color: isSending ? AppTheme.accent : AppTheme.success,
                        ),
                        const SizedBox(width: 4),
                        Text('${isSending ? 'To' : 'From'} ${transfer.peerName}', style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(width: 8),
                        Text(transfer.file.formattedSize, style: Theme.of(context).textTheme.labelSmall),
                      ],
                    ),
                  ],
                ),
              ),
              _StatusIcon(status: transfer.status),
            ],
          ),
          if (isActive) ...[
            const SizedBox(height: 12),
            _ProgressBar(transfer: transfer),
          ],
          if (transfer.status == TransferStatus.completed && transfer.savedPath != null) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: onOpen,
              child: Row(
                children: [
                  const Icon(Icons.folder_open_rounded, size: 13, color: AppTheme.accent),
                  const SizedBox(width: 4),
                  Text('Open file', style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AppTheme.accent, fontSize: 12)),
                ],
              ),
            ),
          ],
          if (transfer.status == TransferStatus.failed) ...[
            const SizedBox(height: 8),
            Text(transfer.errorMessage ?? 'Transfer failed',
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: AppTheme.error, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final Transfer transfer;
  const _ProgressBar({required this.transfer});

  @override
  Widget build(BuildContext context) {
    final remaining = transfer.file.size - transfer.bytesTransferred;
    final eta = AppUtils.formatEta(remaining, transfer.speedBytesPerSec);
    final speed = AppUtils.formatSpeed(transfer.speedBytesPerSec);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: transfer.progress,
            backgroundColor: AppTheme.border,
            valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.accent),
            minHeight: 4,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('${transfer.progressPercent}% · $speed', style: Theme.of(context).textTheme.labelSmall),
            Text(eta, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ],
    );
  }
}

class _StatusIcon extends StatelessWidget {
  final TransferStatus status;
  const _StatusIcon({required this.status});

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case TransferStatus.completed:
        return const Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 20);
      case TransferStatus.failed:
        return const Icon(Icons.error_rounded, color: AppTheme.error, size: 20);
      case TransferStatus.cancelled:
        return const Icon(Icons.cancel_rounded, color: AppTheme.textSecondary, size: 20);
      case TransferStatus.inProgress:
        return const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(AppTheme.accent)),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
'@ -Encoding UTF8
