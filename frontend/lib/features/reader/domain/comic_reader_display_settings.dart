/// 漫画阅读器独立显示设置。
class ComicReaderDisplaySettings {
  const ComicReaderDisplaySettings({
    required this.readingMode,
    this.fullWidth = false,
    this.contentWidth = 960,
    this.pageGap = 0,
    this.pageGapCustomized = false,
    this.dualPage = false,
    this.dualPageOverride,
    this.coverOffset = false,
    this.rtlOverride,
    this.imageFit = 'contain',
    this.canvasTheme = 'dark',
  });

  factory ComicReaderDisplaySettings.fromPreferences(
    Map<String, dynamic> preferences, {
    required String defaultReadingMode,
    String? itemId,
  }) {
    final rawMode = preferences['comicReadingMode']?.toString();
    final normalizedMode = switch (rawMode) {
      'book' => 'book',
      'page' || 'swipe' => 'page',
      'scroll' => 'scroll',
      _ => defaultReadingMode,
    };
    final rawWidth =
        (preferences['comicContentWidth'] as num?)?.toDouble() ?? 960;
    final pageGapCustomized =
        preferences['comicPageGapCustomized'] as bool? ?? false;
    final storedGap = (preferences['comicPageGap'] as num?)?.toDouble();
    // 旧版默认自动写出 comicPageGap=8；未由用户显式调过间距时平滑迁移到 0px 无缝衔接。
    final rawGap =
        storedGap == null
            ? 0.0
            : (!pageGapCustomized && storedGap == 8.0 ? 0.0 : storedGap);
    final rawFit = preferences['comicImageFit']?.toString();
    final normalizedFit =
        (rawFit == 'contain' ||
                rawFit == 'fitWidth' ||
                rawFit == 'fitHeight' ||
                rawFit == 'original')
            ? rawFit!
            : 'contain';
    final rawCanvasTheme = preferences['comicCanvasTheme']?.toString();
    final normalizedCanvasTheme =
        (rawCanvasTheme == 'auto' ||
                rawCanvasTheme == 'light' ||
                rawCanvasTheme == 'dark')
            ? rawCanvasTheme!
            : 'dark';
    final rawDualOverride = preferences['comicDualPageOverride'];
    final bool? dualPageOverride =
        rawDualOverride is bool ? rawDualOverride : null;
    final rawDualPage = preferences['comicDualPage'] as bool? ?? false;
    bool? rtlOverride;
    final rawRtlMap = preferences['comicRtlByItem'];
    if (itemId != null && rawRtlMap is Map && rawRtlMap[itemId] is bool) {
      rtlOverride = rawRtlMap[itemId] as bool;
    }
    var coverOffset = false;
    final rawCoverOffsetMap = preferences['comicCoverOffsetByItem'];
    if (itemId != null &&
        rawCoverOffsetMap is Map &&
        rawCoverOffsetMap[itemId] is bool) {
      coverOffset = rawCoverOffsetMap[itemId] as bool;
    }
    return ComicReaderDisplaySettings(
      readingMode: normalizedMode,
      fullWidth: preferences['comicFullWidth'] as bool? ?? false,
      contentWidth: rawWidth.clamp(480, 1440),
      pageGap: rawGap.clamp(0, 24),
      pageGapCustomized: pageGapCustomized,
      dualPage: dualPageOverride ?? rawDualPage,
      dualPageOverride: dualPageOverride,
      coverOffset: coverOffset,
      rtlOverride: rtlOverride,
      imageFit: normalizedFit,
      canvasTheme: normalizedCanvasTheme,
    );
  }

  /// 阅读模式：`book`（3D 仿真翻页）、`page`（水平滑动 Swipe）、`scroll`（竖向卷轴）。
  final String readingMode;
  final bool fullWidth;
  final double contentWidth;
  final double pageGap;
  final bool pageGapCustomized;

  /// 双页跨页浏览开关（保持向后兼容；显式切换时同步写入 [dualPageOverride]）。
  final bool dualPage;

  /// 用户显式覆写的双页跨页开关：
  /// - 非空时严格按用户覆写生效；
  /// - 为空时按模式感知默认（桌面宽屏 `>= 960` 在 Book 模式默认开启双页仿真，Swipe 默认单页）。
  final bool? dualPageOverride;

  /// 双页封面偏移（`Shift Spread +1`）：为 true 时不将第 1 页单独拆作封面，
  /// 直接从第 1–2 页开始两两配对，解决无封面或双扉页漫画的跨页错位。
  final bool coverOffset;

  /// 单本漫画阅读方向覆写（true = RTL 日漫右翻左，null = 跟随清单默认）。
  final bool? rtlOverride;

  /// 图片适应模式：`contain`（适应屏幕）、`fitWidth`（适应宽度）、`fitHeight`（适应高度）、`original`（原图）。
  final String imageFit;

  /// 漫画独立画布外观：`auto`（跟随应用明暗）、`light`（浅色纸底）、`dark`（深色影院）。
  final String canvasTheme;

  /// 结合当前应用亮度解析漫画画布是否为浅色模式。
  bool resolveIsLightCanvas(bool appIsLight) {
    return switch (canvasTheme) {
      'light' => true,
      'dark' => false,
      _ => appIsLight,
    };
  }

  /// 统一判断当前视口是否允许启用跨页（双页 / Book 3D 仿真翻页）。
  ///
  /// 手机横屏（高度 <= 480 且宽 > 高）即使宽度超过 700dp 也保持单页，
  /// 600dp+ 平板与 >= 900dp 桌面窗口统一允许 Book 与双页跨页。
  static bool supportsSpreadViewport({
    required double viewportWidth,
    double? viewportHeight,
  }) {
    final shortSide =
        viewportHeight == null
            ? viewportWidth
            : (viewportWidth < viewportHeight ? viewportWidth : viewportHeight);
    final isShortPhoneLandscape =
        viewportHeight != null &&
        viewportHeight <= 480 &&
        viewportWidth > viewportHeight;
    return !isShortPhoneLandscape && (shortSide >= 600 || viewportWidth >= 900);
  }

  /// 解析当前模式与视口宽度下是否实际启用双页跨页显示。
  bool resolveDualPage({
    required double viewportWidth,
    double? viewportHeight,
    String? mode,
  }) {
    final effectiveMode = mode ?? readingMode;
    final shortSide =
        viewportHeight == null
            ? viewportWidth
            : (viewportWidth < viewportHeight ? viewportWidth : viewportHeight);
    final supportsDual = supportsSpreadViewport(
      viewportWidth: viewportWidth,
      viewportHeight: viewportHeight,
    );
    if (effectiveMode == 'scroll' || !supportsDual) {
      return false;
    }
    if (dualPageOverride != null) {
      return dualPageOverride!;
    }
    if (dualPage) {
      return true;
    }
    // 对齐 READER-PLAN.md:61 / Comic.tsx:26：平板横屏（短边 >= 600 且宽 > 高）默认双页展开。
    final isLandscapeTablet =
        viewportHeight != null &&
        shortSide >= 600 &&
        viewportWidth > viewportHeight;
    return isLandscapeTablet ||
        (effectiveMode == 'book' && viewportWidth >= 960);
  }

  ComicReaderDisplaySettings copyWith({
    String? readingMode,
    bool? fullWidth,
    double? contentWidth,
    double? pageGap,
    bool? dualPage,
    bool? dualPageOverride,
    bool clearDualPageOverride = false,
    bool? coverOffset,
    bool? rtlOverride,
    bool clearRtlOverride = false,
    String? imageFit,
    String? canvasTheme,
  }) {
    final nextDualOverride =
        clearDualPageOverride
            ? null
            : (dualPageOverride ?? dualPage ?? this.dualPageOverride);
    return ComicReaderDisplaySettings(
      readingMode: readingMode ?? this.readingMode,
      fullWidth: fullWidth ?? this.fullWidth,
      contentWidth: contentWidth ?? this.contentWidth,
      pageGap: pageGap ?? this.pageGap,
      pageGapCustomized: pageGap != null ? true : pageGapCustomized,
      dualPage: dualPage ?? dualPageOverride ?? this.dualPage,
      dualPageOverride: nextDualOverride,
      coverOffset: coverOffset ?? this.coverOffset,
      rtlOverride: clearRtlOverride ? null : (rtlOverride ?? this.rtlOverride),
      imageFit: imageFit ?? this.imageFit,
      canvasTheme: canvasTheme ?? this.canvasTheme,
    );
  }

  Map<String, dynamic> toPreferences({
    String? itemId,
    Map<String, dynamic>? existingRtlMap,
    Map<String, dynamic>? existingCoverOffsetMap,
  }) {
    final nextRtlMap = <String, dynamic>{...?existingRtlMap};
    if (itemId != null && rtlOverride != null) {
      nextRtlMap[itemId] = rtlOverride;
    }
    final nextCoverOffsetMap = <String, dynamic>{...?existingCoverOffsetMap};
    if (itemId != null) {
      if (coverOffset) {
        nextCoverOffsetMap[itemId] = true;
      } else {
        nextCoverOffsetMap.remove(itemId);
      }
    }
    return {
      'comicReadingMode': readingMode,
      'comicFullWidth': fullWidth,
      'comicContentWidth': contentWidth,
      'comicPageGap': pageGap,
      if (pageGapCustomized) 'comicPageGapCustomized': true,
      'comicDualPage': dualPageOverride ?? dualPage,
      if (dualPageOverride != null) 'comicDualPageOverride': dualPageOverride,
      'comicImageFit': imageFit,
      'comicCanvasTheme': canvasTheme,
      if (nextRtlMap.isNotEmpty) 'comicRtlByItem': nextRtlMap,
      if (nextCoverOffsetMap.isNotEmpty)
        'comicCoverOffsetByItem': nextCoverOffsetMap,
    };
  }
}

/// 合并出一次要落盘的完整偏好字典。
///
/// 只传单键的 `save` 会把整张偏好覆盖成只剩这一项：字号、主题与漫画显示设置一起丢。
/// 显示设置按"已应用 → 防抖中尚未落盘"的顺序写入：防抖那份是用户更新的最后一次
/// 调整，必须盖过内存里那份旧的，否则它落盘时又把用户刚调过的值盖回去。
/// 同步保留完整的 `comicRtlByItem` 映射，避免单本 RTL 偏好在序列化合并时丢失。
/// [patch] 最后写入，同一键以本次显式改动为准。
Map<String, dynamic> mergeComicReaderPreferences({
  required Map<String, dynamic> current,
  ComicReaderDisplaySettings? pendingDisplaySettings,
  ComicReaderDisplaySettings? appliedDisplaySettings,
  Map<String, dynamic> patch = const {},
  String? itemId,
}) {
  final mergedRtl = <String, dynamic>{};
  final rawCurrentRtl = current['comicRtlByItem'];
  if (rawCurrentRtl is Map) {
    for (final entry in rawCurrentRtl.entries) {
      mergedRtl[entry.key.toString()] = entry.value;
    }
  }
  final mergedCoverOffset = <String, dynamic>{};
  final rawCurrentCoverOffset = current['comicCoverOffsetByItem'];
  if (rawCurrentCoverOffset is Map) {
    for (final entry in rawCurrentCoverOffset.entries) {
      mergedCoverOffset[entry.key.toString()] = entry.value;
    }
  }

  Map<String, dynamic> serialize(ComicReaderDisplaySettings settings) {
    final prefs = settings.toPreferences(
      itemId: itemId,
      existingRtlMap: mergedRtl,
      existingCoverOffsetMap: mergedCoverOffset,
    );
    final updatedRtl = prefs['comicRtlByItem'];
    if (updatedRtl is Map) {
      mergedRtl
        ..clear()
        ..addAll({
          for (final entry in updatedRtl.entries)
            entry.key.toString(): entry.value,
        });
    }
    final updatedCoverOffset = prefs['comicCoverOffsetByItem'];
    mergedCoverOffset.clear();
    if (updatedCoverOffset is Map) {
      mergedCoverOffset.addAll({
        for (final entry in updatedCoverOffset.entries)
          entry.key.toString(): entry.value,
      });
    }
    return prefs;
  }

  final appliedPrefs =
      appliedDisplaySettings == null ? null : serialize(appliedDisplaySettings);
  final pendingPrefs =
      pendingDisplaySettings == null ? null : serialize(pendingDisplaySettings);

  final patchRtl = patch['comicRtlByItem'];
  if (patchRtl is Map) {
    for (final entry in patchRtl.entries) {
      mergedRtl[entry.key.toString()] = entry.value;
    }
  }
  final patchCoverOffset = patch['comicCoverOffsetByItem'];
  if (patchCoverOffset is Map) {
    for (final entry in patchCoverOffset.entries) {
      mergedCoverOffset[entry.key.toString()] = entry.value;
    }
  }

  return {
    ...current,
    if (appliedPrefs != null) ...appliedPrefs,
    if (pendingPrefs != null) ...pendingPrefs,
    ...patch,
    if (mergedRtl.isNotEmpty) 'comicRtlByItem': mergedRtl,
    if (mergedCoverOffset.isNotEmpty)
      'comicCoverOffsetByItem': mergedCoverOffset,
  };
}
