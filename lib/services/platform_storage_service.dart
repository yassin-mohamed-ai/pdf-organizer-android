import 'package:flutter/services.dart';

class StoragePaths {
  final String externalStorage;
  final String appFiles;

  const StoragePaths({
    required this.externalStorage,
    required this.appFiles,
  });
}

class PlatformStorageService {
  static const MethodChannel _channel = MethodChannel('com.pdf_organizer/storage');

  Future<bool> hasStoragePermission() async {
    try {
      final result = await _channel.invokeMethod<bool>('hasStoragePermission');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestStoragePermission() async {
    try {
      final result = await _channel.invokeMethod<bool>('requestStoragePermission');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<StoragePaths> getStoragePaths() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getStoragePaths');
      return StoragePaths(
        externalStorage: (result?['externalStorage'] as String?) ?? '/storage/emulated/0',
        appFiles: (result?['appFiles'] as String?) ?? '/data/user/0/com.pdf_organizer.pdf_organizer/files',
      );
    } catch (_) {
      return const StoragePaths(
        externalStorage: '/storage/emulated/0',
        appFiles: '/data/user/0/com.pdf_organizer.pdf_organizer/files',
      );
    }
  }

  Future<bool> openPdf(String path) async {
    try {
      final result = await _channel.invokeMethod<bool>('openPdf', {'path': path});
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> sharePdf(String path) async {
    try {
      final result = await _channel.invokeMethod<bool>('sharePdf', {'path': path});
      return result ?? false;
    } catch (_) {
      return false;
    }
  }
}
