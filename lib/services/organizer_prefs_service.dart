import 'dart:convert';
import 'dart:io';

import '../models/pdf_file_item.dart';

class OrganizerMetadata {
  final Set<String> favorites;
  final Map<String, PdfCategory> categoryOverrides;
  final Map<String, String> customFolders;
  final List<String> userFolders;

  OrganizerMetadata({
    Set<String>? favorites,
    Map<String, PdfCategory>? categoryOverrides,
    Map<String, String>? customFolders,
    List<String>? userFolders,
  })  : favorites = favorites ?? <String>{},
        categoryOverrides = categoryOverrides ?? <String, PdfCategory>{},
        customFolders = customFolders ?? <String, String>{},
        userFolders = userFolders ?? <String>[];

  Map<String, dynamic> toJson() => {
        'favorites': favorites.toList(),
        'categoryOverrides': categoryOverrides.map(
          (key, value) => MapEntry(key, value.name),
        ),
        'customFolders': customFolders,
        'userFolders': userFolders,
      };

  factory OrganizerMetadata.fromJson(Map<String, dynamic> json) {
    final favList = (json['favorites'] as List<dynamic>? ?? []).cast<String>();
    final rawOverrides =
        (json['categoryOverrides'] as Map<String, dynamic>? ?? {});
    final overrides = <String, PdfCategory>{};
    for (final entry in rawOverrides.entries) {
      final match = PdfCategory.values.where((c) => c.name == entry.value);
      if (match.isNotEmpty) {
        overrides[entry.key] = match.first;
      }
    }
    final rawCustomFolders =
        (json['customFolders'] as Map<String, dynamic>? ?? {});
    final foldersMap = rawCustomFolders.map(
      (key, value) => MapEntry(key, value.toString()),
    );
    final userFolderList =
        (json['userFolders'] as List<dynamic>? ?? []).cast<String>();

    return OrganizerMetadata(
      favorites: favList.toSet(),
      categoryOverrides: overrides,
      customFolders: foldersMap,
      userFolders: userFolderList,
    );
  }
}

class OrganizerPrefsService {
  final String appFilesDir;

  OrganizerPrefsService(this.appFilesDir);

  File get _prefsFile => File('$appFilesDir/pdf_organizer_prefs.json');

  Future<OrganizerMetadata> load() async {
    try {
      final file = _prefsFile;
      if (!await file.exists()) {
        return OrganizerMetadata();
      }
      final content = await file.readAsString();
      if (content.trim().isEmpty) return OrganizerMetadata();
      final decoded = jsonDecode(content) as Map<String, dynamic>;
      return OrganizerMetadata.fromJson(decoded);
    } catch (_) {
      return OrganizerMetadata();
    }
  }

  Future<void> save(OrganizerMetadata metadata) async {
    try {
      final file = _prefsFile;
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      await file.writeAsString(jsonEncode(metadata.toJson()));
    } catch (_) {
      // Ignore persistence errors
    }
  }
}
