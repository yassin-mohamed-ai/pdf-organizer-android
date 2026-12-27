import 'package:material_ui/material_ui.dart';

/// Where the PDF file originated from on the device.
enum PdfSource {
  whatsapp,
  emailDownloads,
  telegram,
  internalStorage;

  String get labelAr {
    switch (this) {
      case PdfSource.whatsapp:
        return 'واتساب';
      case PdfSource.emailDownloads:
        return 'البريد والتنزيلات';
      case PdfSource.telegram:
        return 'تيليجرام';
      case PdfSource.internalStorage:
        return 'الذاكرة الداخلية';
    }
  }

  IconData get icon {
    switch (this) {
      case PdfSource.whatsapp:
        return Icons.chat_rounded;
      case PdfSource.emailDownloads:
        return Icons.mark_email_read_rounded;
      case PdfSource.telegram:
        return Icons.send_rounded;
      case PdfSource.internalStorage:
        return Icons.folder_rounded;
    }
  }

  Color get color {
    switch (this) {
      case PdfSource.whatsapp:
        return const Color(0xFF16A34A);
      case PdfSource.emailDownloads:
        return const Color(0xFF2563EB);
      case PdfSource.telegram:
        return const Color(0xFF0284C7);
      case PdfSource.internalStorage:
        return const Color(0xFF7C3AED);
    }
  }
}

/// Smart topic/document category.
enum PdfCategory {
  invoices,
  work,
  study,
  official,
  other;

  String get labelAr {
    switch (this) {
      case PdfCategory.invoices:
        return 'فواتير وإيصالات';
      case PdfCategory.work:
        return 'عمل وسيرة ذاتية';
      case PdfCategory.study:
        return 'دراسة وكتب';
      case PdfCategory.official:
        return 'مستندات رسمية';
      case PdfCategory.other:
        return 'أخرى';
    }
  }

  IconData get icon {
    switch (this) {
      case PdfCategory.invoices:
        return Icons.receipt_long_rounded;
      case PdfCategory.work:
        return Icons.work_outline_rounded;
      case PdfCategory.study:
        return Icons.menu_book_rounded;
      case PdfCategory.official:
        return Icons.verified_user_outlined;
      case PdfCategory.other:
        return Icons.description_outlined;
    }
  }
}

enum PdfSortOption {
  newest,
  oldest,
  largest,
  smallest,
  nameAsc;

  String get labelAr {
    switch (this) {
      case PdfSortOption.newest:
        return 'الأحدث أولاً';
      case PdfSortOption.oldest:
        return 'الأقدم أولاً';
      case PdfSortOption.largest:
        return 'الأكبر حجماً';
      case PdfSortOption.smallest:
        return 'الأصغر حجماً';
      case PdfSortOption.nameAsc:
        return 'الاسم (أ - ي)';
    }
  }
}

class PdfFileItem {
  final String path;
  final String name;
  final int sizeBytes;
  final DateTime modifiedAt;
  final PdfSource source;
  final PdfCategory category;
  final bool isFavorite;
  final String? customFolder;

  const PdfFileItem({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.source,
    required this.category,
    this.isFavorite = false,
    this.customFolder,
  });

  PdfFileItem copyWith({
    String? path,
    String? name,
    int? sizeBytes,
    DateTime? modifiedAt,
    PdfSource? source,
    PdfCategory? category,
    bool? isFavorite,
    String? customFolder,
    bool clearCustomFolder = false,
  }) {
    return PdfFileItem(
      path: path ?? this.path,
      name: name ?? this.name,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      source: source ?? this.source,
      category: category ?? this.category,
      isFavorite: isFavorite ?? this.isFavorite,
      customFolder: clearCustomFolder ? null : (customFolder ?? this.customFolder),
    );
  }

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes بايت';
    final kb = sizeBytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} ك.ب';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(2)} م.ب';
  }

  String get formattedDate {
    final y = modifiedAt.year.toString().padLeft(4, '0');
    final m = modifiedAt.month.toString().padLeft(2, '0');
    final d = modifiedAt.day.toString().padLeft(2, '0');
    return '$y/$m/$d';
  }

  String get parentFolderName {
    final parts = path.split('/');
    if (parts.length >= 2) {
      return parts[parts.length - 2];
    }
    return '';
  }
}
