import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart' show MediaQuery, Size;
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_preferences_controller.dart';
import 'package:omninest/features/reader/application/reader_progress_snapshot.dart';
import 'package:omninest/features/reader/domain/reader_models.dart'
    show ReaderBookmark, bookmarkAtPosition;
import 'package:omninest/features/reader/presentation/pages/reader_view_page.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_loader.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

/// 按壳层套用阅读默认：只有移动壳层把深色档的正文换成样例的衬线 19/1.85。
///
/// [hasSavedTypography] 为用户是否已经存过字号或行距：存过就不再覆盖，否则每次进书都会
/// 把读者自己拧过的排版打回样例档位。
@visibleForTesting
ReaderViewSettings applyReaderShellDefaults({
  required ReaderViewSettings loaded,
  required bool mobileShell,
  required bool hasSavedTypography,
}) {
  if (!mobileShell || hasSavedTypography) {
    return loaded;
  }
  return loaded.withMobileDefaults();
}

/// 阅读页设置与状态初始化逻辑。
mixin ReaderViewPageSettingsMixin on ConsumerState<ReaderViewPage> {
  ReaderContentLoader? get contentLoader;
  ReaderViewSettings get settings;
  set settings(ReaderViewSettings value);
  Timer? get persistTimer;
  set persistTimer(Timer? value);
  bool get isPageMode;
  String get itemId;
  String get currentChapterId;
  bool get isBookmarked;
  set isBookmarked(bool value);
  List<ReaderBookmark> get bookmarks;
  set bookmarks(List<ReaderBookmark> value);
  bool get showControls;
  set showControls(bool value);
  WindowChromeController get windowChromeController;
  WindowChromeLease? get windowChromeLease;
  set windowChromeLease(WindowChromeLease? value);

  ReaderProgressSnapshot? buildProgressSnapshot({double? progressOverride});

  /// 返回当前翻页切片的字符区间 `[start, end)`（滚动模式或尚未分页时返回 null）。
  (int, int)? currentPageCharRange();

  void repaginateForViewportChange(Size newSize);

  void applySettings(ReaderViewSettings newSettings, {bool persist = true});

  /// 应用沉浸模式系统 UI 设置。
  void applyImmersiveMode(bool immersive) {
    if (immersive) {
      windowChromeLease ??= windowChromeController.acquireImmersive(
        owner: 'reader.view.$itemId',
      );
      return;
    }
    windowChromeLease?.release();
    windowChromeLease = null;
  }

  /// 防抖持久化阅读设置。
  void persistSettings(ReaderViewSettings settings) {
    persistTimer?.cancel();
    persistTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      ref.read(readerPreferencesProvider.notifier).save(settings.toJson());
    });
  }

  /// 视口尺寸变化回调：翻页与滚动模式均需按新列宽重算并保持阅读锚点。
  void onViewportChanged(Size newSize) {
    if (contentLoader == null) return;
    repaginateForViewportChange(newSize);
  }

  /// 从用户偏好快照加载阅读设置。
  Future<void> loadSettings() async {
    final values = await ref.read(readerPreferencesProvider.future);
    if (!mounted) return;
    final loaded =
        values.isEmpty
            ? ReaderViewSettings()
            : ReaderViewSettings.fromJson(values);
    // 移动壳层默认：深色档正文换成衬线 19/1.85（样例 ReaderFocus 书体）；判据与
    // 阅读页其余壳层分叉同源，桌面宽窗浏览器不跟着换档。
    // 用户已经存过字号或行距时尊重其选择，不能让样例档位每次进书都盖掉读者的设置。
    final resolved = applyReaderShellDefaults(
      loaded: loaded,
      mobileShell: shouldUseResponsiveMobileShell(
        mobilePlatform: isMobilePlatform,
        width: MediaQuery.sizeOf(context).width,
      ),
      hasSavedTypography:
          values.containsKey('fontSize') || values.containsKey('lineHeight'),
    );
    final hasLoadedContent = contentLoader != null;
    final layoutDiffers =
        resolved.fontSize != settings.fontSize ||
        resolved.lineHeight != settings.lineHeight ||
        resolved.paragraphSpacing != settings.paragraphSpacing ||
        resolved.fontFamily != settings.fontFamily ||
        resolved.readingMode != settings.readingMode ||
        resolved.pageTurnMode != settings.pageTurnMode ||
        resolved.justify != settings.justify ||
        resolved.marginPreset != settings.marginPreset ||
        resolved.columnMode != settings.columnMode ||
        resolved.followBookTypesetting != settings.followBookTypesetting ||
        resolved.inlineAnnotationMode != settings.inlineAnnotationMode ||
        resolved.immersiveMode != settings.immersiveMode;
    // 冷启动首章先于偏好快照完成加载时，不能裸写 settings 绕过分页器重排与滚动恢复协调；
    // 统一走 applySettings(persist: false) 以取消旧恢复循环、按新排版重算并守住锚点。
    if (hasLoadedContent && layoutDiffers) {
      showControls = !resolved.immersiveMode;
      applySettings(resolved, persist: false);
      applyImmersiveMode(resolved.immersiveMode);
      return;
    }
    setState(() {
      settings = resolved;
      // 进入时先显示 chrome 与样例一致；如果用户上次明确保存了沉浸模式，
      // 则尊重该持久化状态，避免设置异步回来后又把控件闪回屏幕。
      showControls = !resolved.immersiveMode;
    });
    applyImmersiveMode(resolved.immersiveMode);
  }

  /// 检查当前页/当前阅读位置的书签状态，支持同章多书签并防切章竞态回写。
  Future<void> checkBookmarkState() async {
    if (!mounted) return;
    final snapshot = buildProgressSnapshot();
    final requestedChapterId = (snapshot?.chapterId ?? currentChapterId).trim();
    final charOffset = snapshot?.charOffset ?? 0;
    final pageRange = currentPageCharRange();
    try {
      final loadedBookmarks = await ref
          .read(readerDataManagerProvider)
          .loadBookmarks(itemId);
      if (!mounted) return;
      // 异步查询期间若已切章，仅更新全书书签缓存，按最新章节重新判定当前页高亮。
      final liveChapterId = currentChapterId.trim();
      final liveRange =
          liveChapterId == requestedChapterId
              ? (currentPageCharRange() ?? pageRange)
              : currentPageCharRange();
      final liveOffset =
          liveChapterId == requestedChapterId
              ? charOffset
              : (buildProgressSnapshot()?.charOffset ?? 0);
      final nextBookmarked = loadedBookmarks.any(
        (bookmark) => bookmarkAtPosition(
          bookmark,
          chapterId: liveChapterId.isEmpty ? null : liveChapterId,
          charOffset: liveOffset,
          rangeStartOffset: liveRange?.$1,
          rangeEndOffset: liveRange?.$2,
        ),
      );
      final listChanged =
          bookmarks.length != loadedBookmarks.length ||
          !bookmarks.asMap().entries.every(
            (entry) => entry.value.id == loadedBookmarks[entry.key].id,
          );
      if (isBookmarked != nextBookmarked || listChanged) {
        setState(() {
          bookmarks = loadedBookmarks;
          isBookmarked = nextBookmarked;
        });
      }
    } on Exception catch (e) {
      if (kDebugMode) {
        readerDebugLog('ReaderView: bookmark state query failed: $e');
      }
    }
  }
}
