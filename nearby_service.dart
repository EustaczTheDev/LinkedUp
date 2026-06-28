// lib/services/nearby_service.dart
import 'dart:io';
import 'package:nearby_connections/nearby_connections.dart';
import '../core/constants.dart';
import '../models/device.dart';

typedef OnDeviceFound = void Function(Device device);
typedef OnDeviceLost = void Function(String deviceId);
typedef OnConnectionResult = void Function(String deviceId, bool success);
typedef OnDisconnected = void Function(String deviceId);
typedef OnPayloadReceived = void Function(String deviceId, Payload payload);
typedef OnPayloadProgress = void Function(
    String deviceId, PayloadTransferUpdate update);

class NearbyService {
  final Nearby _nearby = Nearby();

  bool _isAdvertising = false;
  bool _isDiscovering = false;

  bool get isAdvertising => _isAdvertising;
  bool get isDiscovering => _isDiscovering;

  String get _userName => Platform.localHostname;

  /// Start advertising this device so others can find it
  Future<void> startAdvertising({
    required OnConnectionResult onConnectionResult,
    required OnPayloadReceived onPayloadReceived,
    required OnPayloadProgress onPayloadProgress,
    required OnDisconnected onDisconnected,
  }) async {
    await _nearby.startAdvertising(
      _userName,
      Strategy.P2P_POINT_TO_POINT,
      onConnectionInitiated: (id, info) {
        _nearby.acceptConnection(
          id,
          onPayLoadRecieved: (deviceId, payload) =>
              onPayloadReceived(deviceId, payload),
          onPayloadTransferUpdate: (deviceId, update) =>
              onPayloadProgress(deviceId, update),
        );
      },
      onConnectionResult: (id, status) {
        onConnectionResult(id, status.statusCode == StatusCode.statusOk);
      },
      onDisconnected: onDisconnected,
      serviceId: AppConstants.serviceId,
    );
    _isAdvertising = true;
  }

  /// Discover nearby devices advertising LinkedUp
  Future<void> startDiscovery({
    required OnDeviceFound onFound,
    required OnDeviceLost onLost,
  }) async {
    await _nearby.startDiscovery(
      _userName,
      Strategy.P2P_POINT_TO_POINT,
      onEndpointFound: (id, name, serviceId) {
        final device = Device(
          id: id,
          name: name,
          type: Device.inferType(name),
          status: DeviceStatus.discovered,
        );
        onFound(device);
      },
      onEndpointLost: (id) {
        if (id != null) onLost(id);
      },
      serviceId: AppConstants.serviceId,
    );
    _isDiscovering = true;
  }

  /// Request connection to a discovered device
  Future<void> connectTo({
    required String deviceId,
    required OnConnectionResult onConnectionResult,
    required OnPayloadReceived onPayloadReceived,
    required OnPayloadProgress onPayloadProgress,
    required OnDisconnected onDisconnected,
  }) async {
    await _nearby.requestConnection(
      _userName,
      deviceId,
      onConnectionInitiated: (id, info) {
        _nearby.acceptConnection(
          id,
          onPayLoadRecieved: (endpointId, payload) =>
              onPayloadReceived(endpointId, payload),
          onPayloadTransferUpdate: (endpointId, update) =>
              onPayloadProgress(endpointId, update),
        );
      },
      onConnectionResult: (id, status) {
        onConnectionResult(id, status.statusCode == StatusCode.statusOk);
      },
      onDisconnected: onDisconnected,
    );
  }

  /// Send raw bytes payload to a connected peer
  Future<void> sendBytes(String deviceId, List<int> bytes) async {
    await _nearby.sendBytesPayload(deviceId, Uint8List.fromList(bytes));
  }

  /// Send a file payload to a connected peer
  Future<int> sendFile(String deviceId, String filePath) async {
    return await _nearby.sendFilePayload(deviceId, filePath);
  }

  /// Disconnect from a peer
  Future<void> disconnect(String deviceId) async {
    await _nearby.disconnectFromEndpoint(deviceId);
  }

  /// Stop advertising
  Future<void> stopAdvertising() async {
    await _nearby.stopAdvertising();
    _isAdvertising = false;
  }

  /// Stop discovery
  Future<void> stopDiscovery() async {
    await _nearby.stopDiscovery();
    _isDiscovering = false;
  }

  /// Stop all nearby activity
  Future<void> stopAll() async {
    await _nearby.stopAllEndpoints();
    _isAdvertising = false;
    _isDiscovering = false;
  }
}
