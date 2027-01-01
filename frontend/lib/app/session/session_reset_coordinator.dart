import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:omninest/app/desktop/desktop_ambient_hints.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/media/omni_media_session.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
import 'package:omninest/features/admin/application/admin_console_controller.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/application/admin_user_controller.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/file_download_url_provider.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_daily_recommendation_controller.dart';
import 'package:omninest/features/music/application/music_history_controller.dart';
import 'package:omninest/features/music/application/music_sleep_timer_controller.dart';
import 'package:omninest/features/music/application/music_platform_library_controller.dart';
import 'package:omninest/features/music/application/music_platform_qr_session_controller.dart';
import 'package:omninest/features/music/application/music_media_session.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/application/music_scan_job_controller.dart';
import 'package:omninest/features/notifications/application/notification_controller.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/application/photo_grid_image_pipeline.dart';
import 'package:omninest/features/portal/application/portal_paged_cards.dart';
import 'package:omninest/features/profile/application/profile_controller.dart';
import 'package:omninest/features/reader/application/reader_book_provider.dart';
import 'package:omninest/features/reader/data/local_book_cache.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_image_provider.dart';
import 'package:omninest/features/reader/application/reader_tts_media_session.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_image.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/video/application/movie_controller.dart';

/// 登录用户变更时需要重置的常驻业务 provider 清单。
///
/// 只收持有用户内容的 provider；全局字典（通知类型、天气配置）与无状态
/// 服务 provider 不在其中。派生 provider（Portal 门面、profile 派生值、
/// 未读计数）分别依赖本清单中的源 provider 或 authSessionProvider，无需
/// 重复列出。
final List<ProviderOrFamily> _resetProviders = <ProviderOrFamily>[
  taskListProvider,
  activeTaskSummaryProvider,
  notificationControllerProvider,
  fileBrowserControllerProvider,
  fileStorageStatsProvider,
  movieDashboardProvider,
  movieCenterControllerProvider,
  movieCenterSectionProvider,
  musicDashboardProvider,
  musicCenterControllerProvider,
  // 常驻的睡眠定时器必须随会话重置，否则登出后倒计时仍在跑。
  musicSleepTimerControllerProvider,
  musicHistoryControllerProvider,
  musicPlatformLibraryProvider,
  musicDailyRecommendationProvider,
  musicPlaybackSessionProvider,
  musicScanJobControllerProvider,
  platformQrSessionProvider,
  photoDashboardProvider,
  photoCenterControllerProvider,
  photoListProvider,
  photoFavoritesProvider,
  photoAlbumsProvider,
  appBackdropControllerProvider,
  readerDashboardProvider,
  readerStatsProvider,
  readerStatsOverviewProvider,
  readerCenterControllerProvider,
  adminConsoleSummaryProvider,
  adminRolesProvider,
  adminConfigsProvider,
  adminTasksProvider,
  adminDlqProvider,
  adminLogsProvider,
  adminStorageProvider,
  adminExternalStorageProvider,
  adminConnectorOAuthAppsProvider,
  adminSessionsProvider,
  adminLoginAuditProvider,
  adminConsoleControllerProvider,
  adminUserControllerProvider,
  userSessionsProvider,
  // 门户分页卡片缓存用户内容（照片、书架、队列、影视），换号后必须重置，
  // 避免上一账号的数据在新账号首次进入门户前可见。
  portalContinueWatchingProvider,
  portalRecentPhotosProvider,
  portalPlaybackQueueProvider,
  portalReaderShelfProvider,
  portalVideoPreviewProvider,
  // 桌面导航历史、环境光壁纸提示与壳层详情坞/浮层持有上一账号的访问路径与预览数据，换号必须清空。
  desktopHistoryProvider,
  desktopShellProvider,
  desktopAmbientHintProvider,
];

/// 监听登录会话变更，并在已有登录用户发生变化时重置全部常驻业务 provider。
///
/// 覆盖登出（用户→未认证）、换号（用户 A→B）与 401 强制登出三条路径，
/// 三者都表现为 authSessionProvider 的用户身份变化。此前没有登录用户的
/// 冷启动与同用户 token 刷新不触发，避免无意义的批量失效。
///
/// 过渡帧（AsyncLoading）一律跳过，身份改由 lastUserId 自己记：拿 prev/next 两侧
/// 即时值比较时，一帧过渡态会被当成"登出"触发整站失效，紧接着真正落地的 A→B 又因为
/// prev 是过渡帧取不到前值而被漏掉。
final sessionResetCoordinatorProvider = Provider<void>((ref) {
  String? lastUserId = ref.read(authSessionProvider).value?.user?.id;
  ref.listen<AsyncValue<AuthSessionState>>(authSessionProvider, (_, next) {
    if (next.isLoading) {
      return;
    }
    final nextId = next.value?.user?.id;
    final prevId = lastUserId;
    lastUserId = nextId;
    if (prevId == null || prevId == nextId) {
      return;
    }
    // 静态进程内缓存不随 provider 销毁，换号必须显式清掉。
    ReaderCoverByteCache.clear();
    clearReaderBookMemoryCaches();
    resetMusicMediaSessionForAccountChange();
    unawaited(OmniMediaSessionCoordinator.releaseAllForSessionReset());
    unawaited(clearStagedReaderTtsCoverFiles());
    // 云端壁纸索引在 backdrop controller 重建时按账号归属清理，避免在
    // 同步会话监听里强行打开 drift 导致测试/冷启动竞态。
    // 会话级缓存只按文件/条目 ID 索引，不含账号归属：签名下载地址、文本预览、
    // 照片详情（含原图签名地址）与 data URI 解码结果都必须随账号切换失效。
    clearFileDownloadUrlCaches();
    ref.read(photoDetailMemoryCacheProvider).clear();
    unawaited(PhotoGridImagePipeline.instance.clearAllCaches());
    clearReaderDataUriDecodeCache();
    // 阅读器解密生成的 *.plain.session.* 临时文件不随 provider 销毁：
    // 异常退出时它们还留在上一账号的缓存目录里，换号链路必须主动扫掉。
    unawaited(LocalBookCache.purgePlainSessionFiles(prevId));
    // 清除持久化在 SharedPreferences 中的桌面壁纸环境光封面，避免切换账号后看到上一账号私密图片。
    unawaited(ref.read(desktopAmbientHintProvider.notifier).clearAll());
    // 先递增会话世代：已接入世代的 provider 以依赖变化语义重建，旧账号
    // 数据不会被当作可访问旧值渲染（失效清单中未接入世代的 provider 仍
    // 由下方 invalidate 兜底重建）。
    ref.read(sessionEpochProvider.notifier).bump();
    for (final provider in _resetProviders) {
      ref.invalidate(provider);
    }
  });
});
