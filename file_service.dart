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
