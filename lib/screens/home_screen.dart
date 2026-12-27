import 'package:material_ui/material_ui.dart';

import '../models/pdf_file_item.dart';
import '../services/organizer_prefs_service.dart';
import '../services/pdf_scanner_service.dart';
import '../services/platform_storage_service.dart';
import '../widgets/pdf_file_card.dart';
import '../widgets/permission_gate_view.dart';

enum _SourceFilter {
  all,
  whatsapp,
  emailDownloads,
  telegram,
  internalStorage,
  favorites,
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final PlatformStorageService _platform = PlatformStorageService();
  final PdfScannerService _scanner = PdfScannerService();

  OrganizerPrefsService? _prefsService;
  OrganizerMetadata _metadata = OrganizerMetadata();
  String _externalStorageRoot = '/storage/emulated/0';

  bool _hasPermission = false;
  bool _isCheckingPermission = true;
  bool _isScanning = false;
  bool _isSearching = false;

  List<PdfFileItem> _allFiles = [];
  _SourceFilter _selectedSource = _SourceFilter.all;
  PdfCategory? _selectedCategory;
  PdfSortOption _sortOption = PdfSortOption.newest;
  String _searchQuery = '';

  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_hasPermission) {
      _checkAndScan();
    }
  }

  Future<void> _initialize() async {
    final paths = await _platform.getStoragePaths();
    _externalStorageRoot = paths.externalStorage;
    _prefsService = OrganizerPrefsService(paths.appFiles);
    _metadata = await _prefsService!.load();
    await _checkAndScan();
  }

  Future<void> _checkAndScan() async {
    setState(() => _isCheckingPermission = true);
    final granted = await _platform.hasStoragePermission();
    if (!mounted) return;
    setState(() {
      _hasPermission = granted;
      _isCheckingPermission = false;
    });
    if (granted) {
      await _scanFiles();
    }
  }

  Future<void> _requestPermission() async {
    final granted = await _platform.requestStoragePermission();
    if (granted && mounted) {
      setState(() => _hasPermission = true);
      await _scanFiles();
    }
  }

  Future<void> _scanFiles() async {
    if (_isScanning) return;
    setState(() => _isScanning = true);
    try {
      final result = await _scanner.scanAllPdfs(
        externalStorageRoot: _externalStorageRoot,
        metadata: _metadata,
      );
      if (!mounted) return;
      setState(() {
        _allFiles = result.files;
      });
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  List<PdfFileItem> get _filteredFiles {
    final query = _searchQuery.trim().toLowerCase();
    final filtered = _allFiles.where((item) {
      switch (_selectedSource) {
        case _SourceFilter.all:
          break;
        case _SourceFilter.whatsapp:
          if (item.source != PdfSource.whatsapp) return false;
          break;
        case _SourceFilter.emailDownloads:
          if (item.source != PdfSource.emailDownloads) return false;
          break;
        case _SourceFilter.telegram:
          if (item.source != PdfSource.telegram) return false;
          break;
        case _SourceFilter.internalStorage:
          if (item.source != PdfSource.internalStorage) return false;
          break;
        case _SourceFilter.favorites:
          if (!item.isFavorite) return false;
          break;
      }

      if (_selectedCategory != null && item.category != _selectedCategory) {
        return false;
      }

      if (query.isNotEmpty) {
        final matchesName = item.name.toLowerCase().contains(query);
        final matchesPath = item.path.toLowerCase().contains(query);
        if (!matchesName && !matchesPath) return false;
      }

      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (_sortOption) {
        case PdfSortOption.newest:
          return b.modifiedAt.compareTo(a.modifiedAt);
        case PdfSortOption.oldest:
          return a.modifiedAt.compareTo(b.modifiedAt);
        case PdfSortOption.largest:
          return b.sizeBytes.compareTo(a.sizeBytes);
        case PdfSortOption.smallest:
          return a.sizeBytes.compareTo(b.sizeBytes);
        case PdfSortOption.nameAsc:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
    });

    return filtered;
  }

  int _countForSource(_SourceFilter filter) {
    switch (filter) {
      case _SourceFilter.all:
        return _allFiles.length;
      case _SourceFilter.whatsapp:
        return _allFiles.where((e) => e.source == PdfSource.whatsapp).length;
      case _SourceFilter.emailDownloads:
        return _allFiles
            .where((e) => e.source == PdfSource.emailDownloads)
            .length;
      case _SourceFilter.telegram:
        return _allFiles.where((e) => e.source == PdfSource.telegram).length;
      case _SourceFilter.internalStorage:
        return _allFiles
            .where((e) => e.source == PdfSource.internalStorage)
            .length;
      case _SourceFilter.favorites:
        return _allFiles.where((e) => e.isFavorite).length;
    }
  }

  String _formatTotalSize(List<PdfFileItem> items) {
    final totalBytes = items.fold<int>(0, (sum, item) => sum + item.sizeBytes);
    if (totalBytes < 1024 * 1024) {
      return '${(totalBytes / 1024).toStringAsFixed(1)} ك.ب';
    }
    final mb = totalBytes / (1024 * 1024);
    if (mb < 1024) {
      return '${mb.toStringAsFixed(1)} م.ب';
    }
    return '${(mb / 1024).toStringAsFixed(2)} ج.ب';
  }

  Future<void> _toggleFavorite(PdfFileItem item) async {
    final updated = Set<String>.from(_metadata.favorites);
    if (updated.contains(item.path)) {
      updated.remove(item.path);
    } else {
      updated.add(item.path);
    }
    _metadata = OrganizerMetadata(
      favorites: updated,
      categoryOverrides: _metadata.categoryOverrides,
      customFolders: _metadata.customFolders,
      userFolders: _metadata.userFolders,
    );
    await _prefsService?.save(_metadata);
    setState(() {
      _allFiles = _allFiles
          .map(
            (e) => e.path == item.path
                ? e.copyWith(isFavorite: updated.contains(item.path))
                : e,
          )
          .toList();
    });
  }

  Future<void> _changeCategory(PdfFileItem item, PdfCategory category) async {
    final overrides = Map<String, PdfCategory>.from(_metadata.categoryOverrides);
    overrides[item.path] = category;
    _metadata = OrganizerMetadata(
      favorites: _metadata.favorites,
      categoryOverrides: overrides,
      customFolders: _metadata.customFolders,
      userFolders: _metadata.userFolders,
    );
    await _prefsService?.save(_metadata);
    setState(() {
      _allFiles = _allFiles
          .map(
            (e) => e.path == item.path ? e.copyWith(category: category) : e,
          )
          .toList();
    });
  }

  Future<void> _openPdf(PdfFileItem item) async {
    final ok = await _platform.openPdf(item.path);
    if (!ok && mounted) {
      _showSnack('تعذر فتح الملف. تأكد من وجود قارئ PDF على جهازك.');
    }
  }

  Future<void> _sharePdf(PdfFileItem item) async {
    final ok = await _platform.sharePdf(item.path);
    if (!ok && mounted) {
      _showSnack('تعذر مشاركة الملف.');
    }
  }

  Future<void> _renamePdf(PdfFileItem item) async {
    final baseName = item.name.toLowerCase().endsWith('.pdf')
        ? item.name.substring(0, item.name.length - 4)
        : item.name;
    final controller = TextEditingController(text: baseName);

    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إعادة تسمية الملف'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'الاسم الجديد',
            suffixText: '.pdf',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );

    if (newName == null || newName.trim().isEmpty) return;
    try {
      final updatedPath = await _scanner.renameFile(item, newName);
      if (updatedPath != null) {
        _showSnack('تمت إعادة تسمية الملف بنجاح');
        await _scanFiles();
      } else {
        _showSnack('تعذر إعادة تسمية الملف');
      }
    } catch (_) {
      _showSnack('حدث خطأ أثناء إعادة التسمية');
    }
  }

  Future<void> _deletePdf(PdfFileItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الملف؟'),
        content: Text('سيتم حذف "${item.name}" نهائياً من ذاكرة الجهاز.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    try {
      final deleted = await _scanner.deleteFile(item);
      if (deleted) {
        setState(() {
          _allFiles.removeWhere((e) => e.path == item.path);
        });
        _showSnack('تم حذف الملف');
      } else {
        _showSnack('تعذر حذف الملف');
      }
    } catch (_) {
      _showSnack('حدث خطأ أثناء حذف الملف');
    }
  }

  Future<void> _showAutoOrganizeDialog() async {
    final targetFiles = _filteredFiles;
    if (targetFiles.isEmpty) {
      _showSnack('لا توجد ملفات لترتيبها في المجلدات');
      return;
    }

    bool bySource = true;
    bool moveFiles = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('ترتيب تلقائي في مجلدات'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'سيتم ترتيب ${targetFiles.length} ملف داخل:\nDocuments/PDF_Organizer',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              const Text(
                'طريقة الترتيب:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              RadioGroup<bool>(
                groupValue: bySource,
                onChanged: (v) => setDialogState(() => bySource = v ?? true),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RadioListTile<bool>(
                      value: true,
                      title: Text('حسب المصدر (واتساب / البريد / الذاكرة)'),
                      contentPadding: EdgeInsets.zero,
                    ),
                    RadioListTile<bool>(
                      value: false,
                      title: Text(
                          'حسب التصنيف الذكي (فواتير / دراسة / عمل...)'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
              const Divider(),
              SwitchListTile(
                value: moveFiles,
                contentPadding: EdgeInsets.zero,
                title: const Text('نقل الملفات بدلاً من نسخها'),
                subtitle: const Text('يحافظ على المساحة لكنه ينقلها من مجلداتها الأصلية'),
                onChanged: (v) => setDialogState(() => moveFiles = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('ابدأ الترتيب'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    setState(() => _isScanning = true);
    try {
      final count = await _scanner.organizeIntoFolders(
        externalStorageRoot: _externalStorageRoot,
        files: targetFiles,
        bySource: bySource,
        moveFiles: moveFiles,
      );
      await _scanFiles();
      _showSnack('تم ترتيب $count ملف في مجلد Documents/PDF_Organizer');
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  void _showFileActionsSheet(PdfFileItem item) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.picture_as_pdf_rounded,
                  color: Color(0xFFDC2626),
                ),
                title: Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${item.source.labelAr} • ${item.formattedSize} • ${item.formattedDate}',
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: const Text('فتح الملف'),
                onTap: () {
                  Navigator.pop(context);
                  _openPdf(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.share_rounded),
                title: const Text('مشاركة'),
                onTap: () {
                  Navigator.pop(context);
                  _sharePdf(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.category_rounded),
                title: const Text('تغيير التصنيف'),
                subtitle: Text('الحالي: ${item.category.labelAr}'),
                onTap: () {
                  Navigator.pop(context);
                  _showCategoryPicker(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.drive_file_rename_outline_rounded),
                title: const Text('إعادة تسمية'),
                onTap: () {
                  Navigator.pop(context);
                  _renamePdf(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('مسار الملف'),
                subtitle: Text(
                  item.path,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  'حذف الملف',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _deletePdf(item);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCategoryPicker(PdfFileItem item) async {
    final chosen = await showDialog<PdfCategory>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('اختر تصنيف الملف'),
        children: PdfCategory.values
            .map(
              (cat) => SimpleDialogOption(
                onPressed: () => Navigator.pop(context, cat),
                child: Row(
                  children: [
                    Icon(cat.icon, size: 20),
                    const SizedBox(width: 12),
                    Text(cat.labelAr),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
    if (chosen != null) {
      await _changeCategory(item, chosen);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final filtered = _filteredFiles;

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'ابحث باسم الملف أو المجلد...',
                  border: InputBorder.none,
                ),
                onChanged: (value) => setState(() => _searchQuery = value),
              )
            : const Text(
                'منظم ملفات PDF',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
        actions: [
          if (_hasPermission) ...[
            IconButton(
              icon: Icon(_isSearching ? Icons.close_rounded : Icons.search_rounded),
              tooltip: _isSearching ? 'إغلاق البحث' : 'بحث',
              onPressed: () {
                setState(() {
                  if (_isSearching) {
                    _isSearching = false;
                    _searchQuery = '';
                    _searchController.clear();
                  } else {
                    _isSearching = true;
                  }
                });
              },
            ),
            PopupMenuButton<PdfSortOption>(
              icon: const Icon(Icons.sort_rounded),
              tooltip: 'ترتيب حسب',
              initialValue: _sortOption,
              onSelected: (option) => setState(() => _sortOption = option),
              itemBuilder: (context) => PdfSortOption.values
                  .map(
                    (option) => PopupMenuItem(
                      value: option,
                      child: Row(
                        children: [
                          if (option == _sortOption)
                            Icon(Icons.check_rounded,
                                size: 18, color: colorScheme.primary)
                          else
                            const SizedBox(width: 18),
                          const SizedBox(width: 8),
                          Text(option.labelAr),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'إعادة فحص الجهاز',
              onPressed: _isScanning ? null : _scanFiles,
            ),
          ],
        ],
      ),
      floatingActionButton: _hasPermission && _allFiles.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: _isScanning ? null : _showAutoOrganizeDialog,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('ترتيب في مجلدات'),
            )
          : null,
      body: _isCheckingPermission
          ? const Center(child: CircularProgressIndicator())
          : !_hasPermission
              ? PermissionGateView(onGrantPressed: _requestPermission)
              : Column(
                  children: [
                    if (_isScanning) const LinearProgressIndicator(minHeight: 3),
                    // Summary banner
                    Container(
                      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            colorScheme.primaryContainer,
                            colorScheme.secondaryContainer,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.analytics_outlined,
                            color: colorScheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'إجمالي الملفات المعروضة: ${filtered.length}  •  الحجم: ${_formatTotalSize(filtered)}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Source filter cards
                    SizedBox(
                      height: 82,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          _SourceFilterCard(
                            label: 'الكل',
                            count: _countForSource(_SourceFilter.all),
                            icon: Icons.all_inbox_rounded,
                            color: colorScheme.primary,
                            selected: _selectedSource == _SourceFilter.all,
                            onTap: () => setState(
                                () => _selectedSource = _SourceFilter.all),
                          ),
                          _SourceFilterCard(
                            label: 'واتساب',
                            count: _countForSource(_SourceFilter.whatsapp),
                            icon: PdfSource.whatsapp.icon,
                            color: PdfSource.whatsapp.color,
                            selected: _selectedSource == _SourceFilter.whatsapp,
                            onTap: () => setState(
                                () => _selectedSource = _SourceFilter.whatsapp),
                          ),
                          _SourceFilterCard(
                            label: 'البريد والتنزيلات',
                            count: _countForSource(_SourceFilter.emailDownloads),
                            icon: PdfSource.emailDownloads.icon,
                            color: PdfSource.emailDownloads.color,
                            selected:
                                _selectedSource == _SourceFilter.emailDownloads,
                            onTap: () => setState(() =>
                                _selectedSource = _SourceFilter.emailDownloads),
                          ),
                          _SourceFilterCard(
                            label: 'الذاكرة الداخلية',
                            count:
                                _countForSource(_SourceFilter.internalStorage),
                            icon: PdfSource.internalStorage.icon,
                            color: PdfSource.internalStorage.color,
                            selected:
                                _selectedSource == _SourceFilter.internalStorage,
                            onTap: () => setState(() => _selectedSource =
                                _SourceFilter.internalStorage),
                          ),
                          _SourceFilterCard(
                            label: 'تيليجرام',
                            count: _countForSource(_SourceFilter.telegram),
                            icon: PdfSource.telegram.icon,
                            color: PdfSource.telegram.color,
                            selected: _selectedSource == _SourceFilter.telegram,
                            onTap: () => setState(
                                () => _selectedSource = _SourceFilter.telegram),
                          ),
                          _SourceFilterCard(
                            label: 'المفضلة',
                            count: _countForSource(_SourceFilter.favorites),
                            icon: Icons.star_rounded,
                            color: const Color(0xFFF59E0B),
                            selected:
                                _selectedSource == _SourceFilter.favorites,
                            onTap: () => setState(() =>
                                _selectedSource = _SourceFilter.favorites),
                          ),
                        ],
                      ),
                    ),
                    // Smart category filter chips
                    SizedBox(
                      height: 46,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: FilterChip(
                              label: const Text('كل التصنيفات'),
                              selected: _selectedCategory == null,
                              onSelected: (_) =>
                                  setState(() => _selectedCategory = null),
                            ),
                          ),
                          ...PdfCategory.values.map(
                            (cat) => Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: FilterChip(
                                avatar: Icon(cat.icon, size: 16),
                                label: Text(cat.labelAr),
                                selected: _selectedCategory == cat,
                                onSelected: (selected) => setState(() {
                                  _selectedCategory = selected ? cat : null;
                                }),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Files list
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.find_in_page_outlined,
                                    size: 64,
                                    color: colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.5),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _isScanning
                                        ? 'جاري البحث عن ملفات PDF...'
                                        : 'لا توجد ملفات PDF مطابقة',
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _scanFiles,
                              child: ListView.builder(
                                padding: const EdgeInsets.only(bottom: 88),
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final item = filtered[index];
                                  return PdfFileCard(
                                    item: item,
                                    onTap: () => _openPdf(item),
                                    onMoreTap: () => _showFileActionsSheet(item),
                                    onFavoriteToggle: () => _toggleFavorite(item),
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                ),
    );
  }
}

class _SourceFilterCard extends StatelessWidget {
  final String label;
  final int count;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _SourceFilterCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Material(
        color: selected
            ? color.withValues(alpha: 0.16)
            : colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? color
                    : colorScheme.outlineVariant.withValues(alpha: 0.4),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: 6),
                    Text(
                      '$count',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: selected ? color : colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected ? color : colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
