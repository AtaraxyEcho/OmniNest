import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/utils/status_labels.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';

/// 影片存储来源徽章：在详情、分集与管理列表中清晰标识外部 S3、外部网盘、本机挂载与托管存储。
class MovieSourceBadge extends StatelessWidget {
  const MovieSourceBadge({
    required this.storageSourceKind,
    this.hideWhenManaged = false,
    super.key,
  });

  final String? storageSourceKind;
  final bool hideWhenManaged;

  @override
  Widget build(BuildContext context) {
    final normalized = (storageSourceKind ?? 'MANAGED').toUpperCase();
    if (hideWhenManaged && normalized == 'MANAGED') {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final label = storageSourceKindLabel(l10n, normalized);
    final isExternal =
        normalized == 'S3_EXTERNAL' || normalized == 'RCLONE_EXTERNAL';
    if (DesktopShellScope.isHosted(context)) {
      final skin = DesktopSkin.of(context);
      final tone = isExternal ? skin.accent : skin.text3;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: tone.withValues(alpha: 0.3)),
        ),
        child: Text(label, style: DesktopType.micro(tone)),
      );
    }
    final env = context.env;
    final tone = isExternal ? env.accentInk : env.inkMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tone.withValues(alpha: 0.28)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppTypography.labelSmall,
          fontWeight: FontWeight.w600,
          color: tone,
        ),
      ),
    );
  }
}

/// 根据当前用户权限与影片可写标记决定外部复制模式：管理员或写权限原地晋升，普通成员另存到个人网盘。
String resolveExternalPromoteMode(
  MovieVideoItem item,
  Set<String> permissions,
) {
  final canInPlace =
      item.writable || permissions.contains('media:library:manage');
  return canInPlace ? 'IN_PLACE' : 'PERSONAL_COPY';
}

/// 根据复制模式返回对应的用户可见按钮文案。
String externalPromoteActionLabel(
  AppLocalizations l10n,
  MovieVideoItem item,
  Set<String> permissions,
) {
  return resolveExternalPromoteMode(item, permissions) == 'IN_PLACE'
      ? l10n.videoPromoteToManaged
      : l10n.videoSaveToPersonalDrive;
}
