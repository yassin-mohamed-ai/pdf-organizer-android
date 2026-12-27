import 'package:material_ui/material_ui.dart';

class PermissionGateView extends StatelessWidget {
  final VoidCallback onGrantPressed;

  const PermissionGateView({
    super.key,
    required this.onGrantPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.folder_special_rounded,
                size: 48,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'إذن الوصول إلى الملفات',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'لتجميع وترتيب جميع ملفات PDF تلقائياً من الواتساب والبريد الإلكتروني والتنزيلات والذاكرة الداخلية، يرجى منح التطبيق صلاحية الوصول إلى ملفات الجهاز.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Card(
              elevation: 0,
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    _PermissionSourceRow(
                      icon: Icons.chat_rounded,
                      color: Color(0xFF16A34A),
                      text: 'مجلدات مستندات واتساب وواتساب للأعمال',
                    ),
                    SizedBox(height: 10),
                    _PermissionSourceRow(
                      icon: Icons.mark_email_read_rounded,
                      color: Color(0xFF2563EB),
                      text: 'مرفقات البريد الإلكتروني ومجلد التنزيلات',
                    ),
                    SizedBox(height: 10),
                    _PermissionSourceRow(
                      icon: Icons.folder_rounded,
                      color: Color(0xFF7C3AED),
                      text: 'الذاكرة الداخلية والمستندات وتيليجرام',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: onGrantPressed,
              icon: const Icon(Icons.lock_open_rounded),
              label: const Text('منح الصلاحية الآن'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionSourceRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _PermissionSourceRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
