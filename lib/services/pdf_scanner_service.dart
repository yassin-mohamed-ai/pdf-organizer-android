import 'dart:io';
import 'dart:isolate';

import '../models/pdf_file_item.dart';
import 'organizer_prefs_service.dart';

class PdfScanResult {
  final List<PdfFileItem> files;
  final Duration elapsed;

  const PdfScanResult({
    required this.files,
    required this.elapsed,
  });
}

class PdfScannerService {
  static const List<String> _skipFolderNames = [
    '.thumbnails',
    '.trash',
    '.cache',
    'cache',
  ];

  /// Scans internal storage, WhatsApp (legacy & Android 11+ scoped media),
  /// Email/Downloads, and Telegram for PDF files inside a background Isolate.
  Future<PdfScanResult> scanAllPdfs({
    required String externalStorageRoot,
    required OrganizerMetadata metadata,
  }) async {
    final stopwatch = Stopwatch()..start();

    final rawItems = await Isolate.run(() => _scanInIsolate(externalStorageRoot));

    final items = rawItems.map((raw) {
      final path = raw.path;
      final source = detectSource(path);
      final category =
          metadata.categoryOverrides[path] ?? detectCategory(raw.name, path);
      return PdfFileItem(
        path: path,
        name: raw.name,
        sizeBytes: raw.sizeBytes,
        modifiedAt: DateTime.fromMillisecondsSinceEpoch(raw.modifiedMs),
        source: source,
        category: category,
        isFavorite: metadata.favorites.contains(path),
        customFolder: metadata.customFolders[path],
      );
    }).toList();

    stopwatch.stop();
    return PdfScanResult(files: items, elapsed: stopwatch.elapsed);
  }

  static List<_RawPdfEntry> _scanInIsolate(String rootPath) {
    final seenPaths = <String>{};
    final results = <_RawPdfEntry>[];

    // Priority directories first (WhatsApp, WhatsApp Business, Downloads/Email, Documents, Telegram)
    final priorityDirs = [
      '$rootPath/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Documents',
      '$rootPath/Android/media/com.whatsapp.w4b/WhatsApp Business/Media/WhatsApp Business Documents',
      '$rootPath/WhatsApp/Media/WhatsApp Documents',
      '$rootPath/WhatsApp Business/Media/WhatsApp Business Documents',
      '$rootPath/Download',
      '$rootPath/Downloads',
      '$rootPath/Documents',
      '$rootPath/Telegram/Telegram Documents',
      rootPath,
    ];

    for (final dirPath in priorityDirs) {
      final dir = Directory(dirPath);
      if (dir.existsSync()) {
        _walkDirectory(dir, results, seenPaths, rootPath);
      }
    }

    return results;
  }

  static void _walkDirectory(
    Directory dir,
    List<_RawPdfEntry> results,
    Set<String> seenPaths,
    String rootPath,
  ) {
    try {
      final entities = dir.listSync(followLinks: false);
      for (final entity in entities) {
        final path = entity.path;
        final lowerPath = path.toLowerCase();

        if (entity is Directory) {
          final folderName = path.split('/').last.toLowerCase();
          if (_skipFolderNames.contains(folderName) ||
              folderName.startsWith('.')) {
            continue;
          }
          // Skip Android/data and Android/obb (restricted on Android 11+),
          // while allowing Android/media (where WhatsApp stores documents).
          if (lowerPath == '${rootPath.toLowerCase()}/android/data' ||
              lowerPath == '${rootPath.toLowerCase()}/android/obb') {
            continue;
          }
          _walkDirectory(entity, results, seenPaths, rootPath);
        } else if (entity is File) {
          if (lowerPath.endsWith('.pdf') && !seenPaths.contains(path)) {
            seenPaths.add(path);
            try {
              final stat = entity.statSync();
              if (stat.size > 0) {
                results.add(
                  _RawPdfEntry(
                    path: path,
                    name: path.split('/').last,
                    sizeBytes: stat.size,
                    modifiedMs: stat.modified.millisecondsSinceEpoch,
                  ),
                );
              }
            } catch (_) {
              // Skip unreadable file
            }
          }
        }
      }
    } catch (_) {
      // Skip unreadable directory
    }
  }

  static PdfSource detectSource(String path) {
    final lower = path.toLowerCase();
    if (lower.contains('whatsapp')) {
      return PdfSource.whatsapp;
    }
    if (lower.contains('telegram')) {
      return PdfSource.telegram;
    }
    if (lower.contains('/download/') ||
        lower.contains('/downloads/') ||
        lower.contains('gmail') ||
        lower.contains('outlook') ||
        lower.contains('email') ||
        lower.contains('mail')) {
      return PdfSource.emailDownloads;
    }
    return PdfSource.internalStorage;
  }

  static PdfCategory detectCategory(String fileName, String path) {
    final text = '$fileName $path'.toLowerCase();

    const invoiceKeywords = [
      'invoice',
      'receipt',
      'bill',
      'payment',
      'order',
      'فاتور',
      'ايصال',
      'إيصال',
      'سند',
      'دفع',
      'حساب',
    ];
    if (invoiceKeywords.any(text.contains)) {
      return PdfCategory.invoices;
    }

    const officialKeywords = [
      'passport',
      'id',
      'national',
      'certificate',
      'license',
      'visa',
      'هوية',
      'جواز',
      'شهادة',
      'رخصة',
      'تأشيرة',
      'عقد',
      'وثيقة',
    ];
    if (officialKeywords.any(text.contains)) {
      return PdfCategory.official;
    }

    const workKeywords = [
      'cv',
      'resume',
      'report',
      'proposal',
      'contract',
      'salary',
      'meeting',
      'سيرة',
      'تقرير',
      'عمل',
      'مشروع',
      'راتب',
      'عرض',
    ];
    if (workKeywords.any(text.contains)) {
      return PdfCategory.work;
    }

    const studyKeywords = [
      'book',
      'lecture',
      'exam',
      'notes',
      'study',
      'course',
      'chapter',
      'كتاب',
      'محاضر',
      'ملخص',
      'اختبار',
      'امتحان',
      'درس',
      'مذكرة',
      'واجب',
    ];
    if (studyKeywords.any(text.contains)) {
      return PdfCategory.study;
    }

    return PdfCategory.other;
  }

  /// Organizes files physically into `/storage/emulated/0/Documents/PDF_Organizer/<folder>`
  /// either by copying or moving them.
  Future<int> organizeIntoFolders({
    required String externalStorageRoot,
    required List<PdfFileItem> files,
    required bool bySource,
    required bool moveFiles,
  }) async {
    final baseDir = Directory('$externalStorageRoot/Documents/PDF_Organizer');
    if (!await baseDir.exists()) {
      await baseDir.create(recursive: true);
    }

    int count = 0;
    for (final item in files) {
      final subFolder = bySource ? item.source.labelAr : item.category.labelAr;
      final targetDir = Directory('${baseDir.path}/$subFolder');
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      // Skip if already inside this target directory
      if (item.path.startsWith('${targetDir.path}/')) {
        continue;
      }

      final sourceFile = File(item.path);
      if (!await sourceFile.exists()) continue;

      final targetFile = _uniqueTargetFile(targetDir.path, item.name);
      try {
        if (moveFiles) {
          try {
            await sourceFile.rename(targetFile.path);
          } catch (_) {
            await sourceFile.copy(targetFile.path);
            await sourceFile.delete();
          }
        } else {
          await sourceFile.copy(targetFile.path);
        }
        count++;
      } catch (_) {
        // Continue with remaining files
      }
    }
    return count;
  }

  Future<String?> renameFile(PdfFileItem item, String newName) async {
    final cleanName = newName.trim().endsWith('.pdf')
        ? newName.trim()
        : '${newName.trim()}.pdf';
    final file = File(item.path);
    if (!await file.exists()) return null;
    final newPath = '${file.parent.path}/$cleanName';
    if (newPath == item.path) return item.path;
    final renamed = await file.rename(newPath);
    return renamed.path;
  }

  Future<bool> deleteFile(PdfFileItem item) async {
    final file = File(item.path);
    if (await file.exists()) {
      await file.delete();
      return true;
    }
    return false;
  }

  File _uniqueTargetFile(String dirPath, String fileName) {
    var candidate = File('$dirPath/$fileName');
    if (!candidate.existsSync()) return candidate;

    final dotIndex = fileName.lastIndexOf('.');
    final base = dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName;
    final ext = dotIndex > 0 ? fileName.substring(dotIndex) : '.pdf';

    int index = 1;
    while (candidate.existsSync()) {
      candidate = File('$dirPath/${base}_$index$ext');
      index++;
    }
    return candidate;
  }
}

class _RawPdfEntry {
  final String path;
  final String name;
  final int sizeBytes;
  final int modifiedMs;

  const _RawPdfEntry({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.modifiedMs,
  });
}
