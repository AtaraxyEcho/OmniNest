part of 'comic_reader_settings_panel.dart';

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: TextStyle(
      color: color,
      fontSize: AppTypography.bodySmall,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.3,
    ),
  );
}
