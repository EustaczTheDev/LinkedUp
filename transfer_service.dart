// lib/services/transfer_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:nearby_connections/nearby_connections.dart';
import '../core/constants.dart';
import '../models/file_item.dart';
import '../models/transfer.dart';
import 'file_service.dart';
import 'nearby_service.dart';

typedef OnTransferUpdate = void Function(Transfer transfer);

/// Metadata packet sent before the file payload
class _TransferMeta {
  final String transferId;
  final String fileName;
  final int fileSize;
  final String mimeType;

  _TransferMeta({
    required this.transferId,
    required this.fileName,
    required this.fileSize,
    required this.mimeType,
  });

  Map<String, dynamic> toJson() => {
        'transferId': transferId,
        'fileName': fileName,
        'fileSize': fileSize,
        'mimeType': mimeType,
      };

  factory _TransferMeta.fromJson(Map<String, dynamic> json) => _TransferMeta(
        transferId: json['transferId'],
        fileName: json['fileName'],
        fileSize: json['fileSize'],
        mimeType: json['mimeType'],
      );
}

class TransferService {
  final NearbyService _nearby;
  final OnTransferUpdate onUpdate;

  // Active transfers keyed by transferId
  final Map<String, Transfer> _transfers = {};

  // Pending file payloads waiting for metadata (payloadId -> deviceId)
  final Map<int, String> _pendingPayloads = {};

  // Metadata by payloadId
  final Map<int, _TransferMeta> _metaByPayload = {};

  // Save path tracked during receive (payloadId -> path)
  final Map<int, String> _savePaths = {};

  // Speed tracking
  final Map<String, int> _lastBytes = {};
  final Map<String, DateTime> _lastTime = {};

  TransferService({required NearbyService nearby, required this.onUpdate})
      : _nearby = nearby;

  Map<String, Transfer> get transfers => Map.unmodifiable(_transfers);

  /// Send a file to a connected peer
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
      // 1. Send metadata first as bytes
      final meta = _TransferMeta(
        transferId: transferId,
        fileName: file.name,
        fileSize: file.size,
        mimeType: file.mimeType,
      );
      final metaBytes = utf8.encode(json.encode({'type': 'meta', ...meta.toJson()}));
      await _nearby.sendBytes(peerId, metaBytes);

      // 2. Send the actual file
      await _nearby.sendFile(peerId, file.path);

      // Update to completed
      _transfers[transferId] = transfer.copyWith(
        status: TransferStatus.completed,
        bytesTransferred: file.size,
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

  /// Handle incoming payload (bytes = metadata, file = actual file)
  void handlePayload(String deviceId, Payload payload, String peerName) {
    if (payload.type == PayloadType.bytes) {
      // Parse metadata
      try {
        final str = utf8.decode(payload.bytes!);
        final map = json.decode(str) as Map<String, dynamic>;
        if (map['type'] == 'meta') {
          final meta = _TransferMeta.fromJson(map);
          // Store meta so we can match it to the upcoming file payload
          // We'll match by device + sequential ordering
          _pendingPayloads[payload.id] = deviceId;
          _metaByPayload[payload.id] = meta;

          // Create a pending transfer
          final fileItem = FileItem(
            name: meta.fileName,
            size: meta.fileSize,
            path: '',
            mimeType: meta.mimeType,
          );
          final transfer = Transfer(
            id: meta.transferId,
            file: fileItem,
            peerId: deviceId,
            peerName: peerName,
            direction: TransferDirection.receiving,
            status: TransferStatus.inProgress,
          );
          _transfers[meta.transferId] = transfer;
          onUpdate(transfer);
        }
      } catch (_) {}
    } else if (payload.type == PayloadType.file) {
      // Find the matching meta (most recent pending for this device)
      final matchingMetaEntry = _metaByPayload.entries
          .where((e) => _pendingPayloads[e.key] == deviceId)
          .lastOrNull;

      if (matchingMetaEntry != null) {
        _metaByPayload.remove(matchingMetaEntry.key);
        _pendingPayloads.remove(matchingMetaEntry.key);
      }
    }
  }

  /// Handle payload progress updates
  void handleProgress(String deviceId, PayloadTransferUpdate update,
      String peerName, String? transferId) async {
    final tid = transferId ?? _findTransferIdByPayload(update.id, deviceId);
    if (tid == null) return;

    final existing = _transfers[tid];
    if (existing == null) return;

    final now = DateTime.now();
    final lastTime = _lastTime[tid];
    final lastBytes = _lastBytes[tid] ?? 0;

    double speed = existing.speedBytesPerSec;
    if (lastTime != null) {
      final elapsed = now.difference(lastTime).inMilliseconds;
      if (elapsed > 0) {
        final delta = update.bytesTransferred - lastBytes;
        speed = (delta / elapsed) * 1000;
      }
    }

    _lastTime[tid] = now;
    _lastBytes[tid] = update.bytesTransferred;

    if (update.status == PayloadStatus.success) {
      // File received — save it
      String? savedPath;
      if (existing.direction == TransferDirection.receiving) {
        savedPath = await FileService.getUniqueSavePath(existing.file.name);
        if (update.filePath != null) {
          await File(update.filePath!).copy(savedPath);
        }
      }

      _transfers[tid] = existing.copyWith(
        status: TransferStatus.completed,
        bytesTransferred: existing.file.size,
        completedAt: DateTime.now(),
        savedPath: savedPath,
      );
      _lastTime.remove(tid);
      _lastBytes.remove(tid);
    } else if (update.status == PayloadStatus.failure) {
      _transfers[tid] = existing.copyWith(
        status: TransferStatus.failed,
        errorMessage: 'Transfer failed',
        completedAt: DateTime.now(),
      );
    } else {
      _transfers[tid] = existing.copyWith(
        bytesTransferred: update.bytesTransferred,
        speedBytesPerSec: speed,
      );
    }

    onUpdate(_transfers[tid]!);
  }

  String? _findTransferIdByPayload(int payloadId, String deviceId) {
    // Find in-progress transfer for this device
    return _transfers.entries
        .where((e) =>
            e.value.peerId == deviceId &&
            e.value.status == TransferStatus.inProgress)
        .lastOrNull
        ?.key;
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

  void clear() {
    _transfers.clear();
    _lastBytes.clear();
    _lastTime.clear();
  }
}
