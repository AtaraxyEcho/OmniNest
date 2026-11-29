import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';

class SlideshowIntervalButton extends StatelessWidget {
  const SlideshowIntervalButton({
    required this.intervalSeconds,
    required this.onSelected,
    super.key,
  });

  static const intervals = <int>[3, 5, 8, 12];

  final int intervalSeconds;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      tooltip:
          '${AppLocalizations.of(context).photosSlideshow}: $intervalSeconds s',
      onSelected: onSelected,
      color: Colors.black.withValues(alpha: 0.86),
      icon: Icon(
        Icons.timer_outlined,
        color: Colors.white.withValues(alpha: 0.80),
        size: 22,
      ),
      itemBuilder:
          (context) => [
            for (final seconds in intervals)
              PopupMenuItem<int>(
                value: seconds,
                child: Row(
                  children: [
                    Icon(
                      seconds == intervalSeconds ? Icons.check_rounded : null,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$seconds s',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
          ],
    );
  }
}
