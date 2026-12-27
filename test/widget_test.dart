import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_organizer/models/pdf_file_item.dart';
import 'package:pdf_organizer/services/organizer_prefs_service.dart';
import 'package:pdf_organizer/services/pdf_scanner_service.dart';

void main() {
  group('PdfScannerService source & category detection', () {
    test('detects WhatsApp paths (legacy and Android 11+)', () {
      expect(
        PdfScannerService.detectSource(
          '/storage/emulated/0/WhatsApp/Media/WhatsApp Documents/doc.pdf',
        ),
        PdfSource.whatsapp,
      );
      expect(
        PdfScannerService.detectSource(
          '/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Documents/invoice.pdf',
        ),
        PdfSource.whatsapp,
      );
    });

    test('detects Email/Downloads paths', () {
      expect(
        PdfScannerService.detectSource(
          '/storage/emulated/0/Download/flight_ticket.pdf',
        ),
        PdfSource.emailDownloads,
      );
      expect(
        PdfScannerService.detectSource(
          '/storage/emulated/0/Documents/gmail_attachment.pdf',
        ),
        PdfSource.emailDownloads,
      );
    });

    test('detects Internal Storage paths', () {
      expect(
        PdfScannerService.detectSource(
          '/storage/emulated/0/Documents/contract.pdf',
        ),
        PdfSource.internalStorage,
      );
    });

    test('detects smart categories for Arabic and English filenames', () {
      expect(
        PdfScannerService.detectCategory('فاتورة_الكهرباء.pdf', '/Download/'),
        PdfCategory.invoices,
      );
      expect(
        PdfScannerService.detectCategory('محاضرة_البرمجة.pdf', '/Documents/'),
        PdfCategory.study,
      );
      expect(
        PdfScannerService.detectCategory('my_cv_2026.pdf', '/Documents/'),
        PdfCategory.work,
      );
      expect(
        PdfScannerService.detectCategory('جواز_السفر.pdf', '/Documents/'),
        PdfCategory.official,
      );
    });

    test('scans and organizes PDFs in a temporary directory', () async {
      final tempRoot = await Directory.systemTemp.createTemp('pdf_org_test_');
      try {
        final waDir = Directory(
          '${tempRoot.path}/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Documents',
        )..createSync(recursive: true);
        final dlDir = Directory('${tempRoot.path}/Download')
          ..createSync(recursive: true);

        File('${waDir.path}/فاتورة_شراء.pdf').writeAsBytesSync([1, 2, 3, 4]);
        File('${dlDir.path}/lecture_notes.pdf').writeAsBytesSync([5, 6, 7]);

        final scanner = PdfScannerService();
        final scanResult = await scanner.scanAllPdfs(
          externalStorageRoot: tempRoot.path,
          metadata: OrganizerMetadata(),
        );

        expect(scanResult.files.length, 2);
        expect(
          scanResult.files.any((f) => f.source == PdfSource.whatsapp),
          isTrue,
        );
        expect(
          scanResult.files.any((f) => f.source == PdfSource.emailDownloads),
          isTrue,
        );

        final organizedCount = await scanner.organizeIntoFolders(
          externalStorageRoot: tempRoot.path,
          files: scanResult.files,
          bySource: true,
          moveFiles: false,
        );
        expect(organizedCount, 2);
        expect(
          Directory('${tempRoot.path}/Documents/PDF_Organizer/واتساب')
              .existsSync(),
          isTrue,
        );
      } finally {
        await tempRoot.delete(recursive: true);
      }
    });
  });
}
