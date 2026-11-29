import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';

/// 阅读模块统一搜索胶囊：16dp 圆角、48dp 命中高度，跟随环境极性。
class ReaderSearchField extends StatelessWidget {
  const ReaderSearchField({
    required this.controller,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: env.line10),
    );
    return SizedBox(
      height: 48,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          return TextField(
            controller: controller,
            textInputAction: TextInputAction.search,
            onChanged: onChanged,
            style: TextStyle(
              color: env.ink,
              fontSize: AppTypography.bodyMedium,
            ),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: env.surfaceTint,
              hintText: l10n.readerSearchBooksHint,
              hintStyle: TextStyle(
                color: env.inkMuted,
                fontSize: AppTypography.bodyMedium,
              ),
              prefixIcon: Icon(Icons.search_rounded, color: env.inkMuted),
              prefixIconConstraints: const BoxConstraints(minWidth: 44),
              suffixIcon:
                  value.text.isEmpty
                      ? null
                      : IconButton(
                        tooltip: l10n.coreClear,
                        onPressed: () {
                          controller.clear();
                          onChanged('');
                        },
                        icon: Icon(Icons.close_rounded, color: env.inkMuted),
                      ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: border,
              enabledBorder: border,
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: env.accentInk),
              ),
            ),
          );
        },
      ),
    );
  }
}
