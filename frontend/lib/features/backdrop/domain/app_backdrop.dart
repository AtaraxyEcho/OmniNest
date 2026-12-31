/// 应用本机背景媒体类型。
enum AppBackdropMediaType {
  image('image'),
  gif('gif'),
  video('video'),
  live('live');

  const AppBackdropMediaType(this.value);

  final String value;

  static AppBackdropMediaType fromValue(Object? value) {
    final text = value?.toString();
    return AppBackdropMediaType.values.firstWhere(
      (type) => type.value == text,
      orElse: () => AppBackdropMediaType.image,
    );
  }
}

/// 背景库接受的素材扩展名(小写),文件选择与系统拖放入口共用。
const List<String> backdropAllowedExtensions = [
  'jpg',
  'jpeg',
  'png',
  'webp',
  'gif',
  'mp4',
  'webm',
  'mov',
  'm4v',
];

/// 文件名是否带有背景库支持的扩展名。
bool isBackdropAllowedFileName(String fileName) {
  final dotIndex = fileName.lastIndexOf('.');
  if (dotIndex < 0 || dotIndex == fileName.length - 1) {
    return false;
  }
  return backdropAllowedExtensions.contains(
    fileName.substring(dotIndex + 1).toLowerCase(),
  );
}

/// 内置默认壁纸的稳定素材 ID,三端一致且不受服务端素材库影响。
const String bundledDefaultWallpaperId = 'bundled-default-wallpaper-v2';

/// 内置实时极光壁纸的稳定标识，用于主背景管线挂接 [LiveAuroraBackdrop]。
const String bundledAuroraWallpaperId = 'bundled-live-aurora-v1';

/// 内置默认壁纸的打包资产地址。
///
/// 各端和登录页共用同一张随包静态照片，避免首次打开或媒体解码失败时出现不同画面。
const String bundledDefaultWallpaperAssetPath =
    'assets/backdrops/default_wallpaper.jpg';

/// 内置默认壁纸的静态预览地址，与实际显示的照片相同。
const String bundledDefaultWallpaperPosterAssetPath =
    bundledDefaultWallpaperAssetPath;

/// 应用背景来源类型。
enum AppBackdropSourceType {
  bundled('bundled'),
  server('server');

  const AppBackdropSourceType(this.value);

  final String value;

  static AppBackdropSourceType fromValue(Object? value) {
    final text = value?.toString();
    return AppBackdropSourceType.values.firstWhere(
      (type) => type.value == text,
      orElse: () => AppBackdropSourceType.bundled,
    );
  }
}

/// 应用本机背景适配方式。
enum AppBackdropFit {
  /// 等比放大铺满并裁切,不变形(系统壁纸默认)。
  cover('cover'),

  /// 完整显示,可配合模糊铺底。
  contain('contain'),

  /// 拉伸铺满,可能变形;仅在用户明确需要时使用。
  fill('fill');

  const AppBackdropFit(this.value);

  final String value;

  static AppBackdropFit fromValue(Object? value) {
    final text = value?.toString();
    return AppBackdropFit.values.firstWhere(
      (fit) => fit.value == text,
      orElse: () => AppBackdropFit.cover,
    );
  }
}

/// cover/fill 裁切或缩放时的对齐锚点。
enum AppBackdropAlignment {
  top('top'),
  center('center'),
  bottom('bottom');

  const AppBackdropAlignment(this.value);

  final String value;

  static AppBackdropAlignment fromValue(Object? value) {
    final text = value?.toString();
    return AppBackdropAlignment.values.firstWhere(
      (alignment) => alignment.value == text,
      orElse: () => AppBackdropAlignment.center,
    );
  }
}

/// 应用背景选择对应的设备类别。
enum AppBackdropSelectionTarget { desktop, mobile }

/// 应用本机背景操作消息。
enum AppBackdropMessage { emptyScan, scanFailed, deleteFailed }

/// 服务端背景素材生命周期状态。
enum AppBackdropAssetStatus {
  ready('READY'),
  processing('PROCESSING'),
  failed('FAILED');

  const AppBackdropAssetStatus(this.value);

  final String value;

  static AppBackdropAssetStatus fromValue(Object? value) {
    final text = value?.toString().toUpperCase();
    return AppBackdropAssetStatus.values.firstWhere(
      (status) => status.value == text,
      orElse: () => AppBackdropAssetStatus.ready,
    );
  }
}

/// 应用本机背景素材。
class AppBackdropAsset {
  const AppBackdropAsset({
    required this.id,
    required this.path,
    required this.title,
    required this.mediaType,
    required this.sourceType,
    required this.fileSize,
    required this.modifiedAt,
    required this.createdAt,
    required this.updatedAt,
    this.sourceDirectory,
    this.width,
    this.height,
    this.durationMs,
    this.thumbnailPath,
    this.localVideoPath,
    this.videoCodec,
    this.webPlayable = true,
    this.missing = false,
    this.status = AppBackdropAssetStatus.ready,
  });

  final String id;

  /// 素材引用:bundled 为本机路径或 Web 打包资产地址,server 素材为签名 URL 缓存。
  final String path;
  final String title;
  final AppBackdropMediaType mediaType;
  final AppBackdropSourceType sourceType;
  final String? sourceDirectory;
  final int fileSize;
  final DateTime modifiedAt;
  final int? width;
  final int? height;
  final int? durationMs;
  final String? thumbnailPath;

  /// 桌面/移动：本机缓存的视频路径;为空则用网络 path。
  final String? localVideoPath;

  /// 服务端探测的视频编码名，图片与探测失败时为空。
  final String? videoCodec;

  /// 视频在 Web 客户端是否可解码；编码未知时按可播处理。
  final bool webPlayable;
  final bool missing;
  final AppBackdropAssetStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isVideo => mediaType == AppBackdropMediaType.video;

  /// 视频已确认无法在 Web 客户端解码；编码未知时不视为不可播。
  bool get isWebPlaybackUnsupported => isVideo && !webPlayable;

  /// 当前素材是否随应用安装包提供。
  bool get isBundled => sourceType == AppBackdropSourceType.bundled;

  /// 是否可被选为当前背景。
  bool get isSelectable => !missing && status == AppBackdropAssetStatus.ready;

  AppBackdropAsset copyWith({
    String? id,
    String? path,
    String? title,
    AppBackdropMediaType? mediaType,
    AppBackdropSourceType? sourceType,
    String? sourceDirectory,
    int? fileSize,
    DateTime? modifiedAt,
    int? width,
    int? height,
    int? durationMs,
    String? thumbnailPath,
    String? localVideoPath,
    bool clearLocalVideoPath = false,
    String? videoCodec,
    bool? webPlayable,
    bool? missing,
    AppBackdropAssetStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AppBackdropAsset(
      id: id ?? this.id,
      path: path ?? this.path,
      title: title ?? this.title,
      mediaType: mediaType ?? this.mediaType,
      sourceType: sourceType ?? this.sourceType,
      sourceDirectory: sourceDirectory ?? this.sourceDirectory,
      fileSize: fileSize ?? this.fileSize,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      width: width ?? this.width,
      height: height ?? this.height,
      durationMs: durationMs ?? this.durationMs,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      localVideoPath:
          clearLocalVideoPath ? null : (localVideoPath ?? this.localVideoPath),
      videoCodec: videoCodec ?? this.videoCodec,
      webPlayable: webPlayable ?? this.webPlayable,
      missing: missing ?? this.missing,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AppBackdropAsset &&
            other.id == id &&
            other.path == path &&
            other.title == title &&
            other.mediaType == mediaType &&
            other.sourceType == sourceType &&
            other.sourceDirectory == sourceDirectory &&
            other.fileSize == fileSize &&
            other.modifiedAt == modifiedAt &&
            other.width == width &&
            other.height == height &&
            other.durationMs == durationMs &&
            other.thumbnailPath == thumbnailPath &&
            other.localVideoPath == localVideoPath &&
            other.videoCodec == videoCodec &&
            other.webPlayable == webPlayable &&
            other.missing == missing &&
            other.status == status &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    path,
    title,
    mediaType,
    sourceType,
    sourceDirectory,
    fileSize,
    modifiedAt,
    width,
    height,
    durationMs,
    thumbnailPath,
    localVideoPath,
    videoCodec,
    webPlayable,
    missing,
    status,
    createdAt,
    updatedAt,
  );
}

/// 应用本机背景设置。
class AppBackdropSettings {
  static const double defaultDimAmount = 0.08;
  static const double desktopDefaultDimAmount = 0.35;
  static const desktopDefaults = AppBackdropSettings(
    dimAmount: desktopDefaultDimAmount,
  );

  const AppBackdropSettings({
    this.enabled = false,
    this.selectedBackdropId,
    this.separateDeviceBackdrops = false,
    this.desktopBackdropId,
    this.mobileBackdropId,
    this.fit = AppBackdropFit.cover,
    this.alignment = AppBackdropAlignment.center,
    this.dimAmount = defaultDimAmount,
    this.blurAmount = 0.0,
    this.videoMuted = true,
  });

  final bool enabled;
  final String? selectedBackdropId;
  final bool separateDeviceBackdrops;
  final String? desktopBackdropId;
  final String? mobileBackdropId;
  final AppBackdropFit fit;
  final AppBackdropAlignment alignment;
  final double dimAmount;
  final double blurAmount;
  final bool videoMuted;

  /// 返回指定设备类别当前使用的背景素材 ID。
  String? selectedBackdropIdFor(AppBackdropSelectionTarget target) {
    if (!separateDeviceBackdrops) {
      return selectedBackdropId;
    }
    return switch (target) {
      AppBackdropSelectionTarget.desktop => desktopBackdropId,
      AppBackdropSelectionTarget.mobile => mobileBackdropId,
    };
  }

  /// 更新指定设备类别的背景选择。
  AppBackdropSettings selectBackdropFor(
    AppBackdropSelectionTarget target,
    String id,
  ) {
    if (!separateDeviceBackdrops) {
      return copyWith(selectedBackdropId: id);
    }
    return switch (target) {
      AppBackdropSelectionTarget.desktop => copyWith(desktopBackdropId: id),
      AppBackdropSelectionTarget.mobile => copyWith(mobileBackdropId: id),
    };
  }

  /// 切换桌面端和移动端背景选择是否隔离。
  AppBackdropSettings withDeviceSeparation(
    bool separate,
    AppBackdropSelectionTarget currentTarget,
  ) {
    if (separate == separateDeviceBackdrops) {
      return this;
    }
    if (separate) {
      return copyWith(
        separateDeviceBackdrops: true,
        desktopBackdropId: desktopBackdropId ?? selectedBackdropId,
        mobileBackdropId: mobileBackdropId ?? selectedBackdropId,
      );
    }
    final currentSelection = selectedBackdropIdFor(currentTarget);
    return copyWith(
      separateDeviceBackdrops: false,
      selectedBackdropId: currentSelection ?? selectedBackdropId,
    );
  }

  /// 清除所有引用指定素材的背景选择。
  AppBackdropSettings removeBackdropSelection(String id) {
    return copyWith(
      clearSelectedBackdropId: selectedBackdropId == id,
      clearDesktopBackdropId: desktopBackdropId == id,
      clearMobileBackdropId: mobileBackdropId == id,
    );
  }

  AppBackdropSettings copyWith({
    bool? enabled,
    String? selectedBackdropId,
    bool clearSelectedBackdropId = false,
    bool? separateDeviceBackdrops,
    String? desktopBackdropId,
    bool clearDesktopBackdropId = false,
    String? mobileBackdropId,
    bool clearMobileBackdropId = false,
    AppBackdropFit? fit,
    AppBackdropAlignment? alignment,
    double? dimAmount,
    double? blurAmount,
    bool? videoMuted,
  }) {
    return AppBackdropSettings(
      enabled: enabled ?? this.enabled,
      selectedBackdropId:
          clearSelectedBackdropId
              ? null
              : selectedBackdropId ?? this.selectedBackdropId,
      separateDeviceBackdrops:
          separateDeviceBackdrops ?? this.separateDeviceBackdrops,
      desktopBackdropId:
          clearDesktopBackdropId
              ? null
              : desktopBackdropId ?? this.desktopBackdropId,
      mobileBackdropId:
          clearMobileBackdropId
              ? null
              : mobileBackdropId ?? this.mobileBackdropId,
      fit: fit ?? this.fit,
      alignment: alignment ?? this.alignment,
      // 上限必须覆盖 UI 的滑块行程（暗化 90%、模糊 24px）与渲染层上限
      // （`app_backdrop_surface.dart` 的 sigma 28）。此前写死 0.86 / 18.0，
      // 滑块后段拖不动、松手回弹，且脏数据被静默截断。
      dimAmount: (dimAmount ?? this.dimAmount).clamp(0.0, 0.90),
      blurAmount: (blurAmount ?? this.blurAmount).clamp(0.0, 28.0),
      videoMuted: videoMuted ?? this.videoMuted,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AppBackdropSettings &&
        other.enabled == enabled &&
        other.selectedBackdropId == selectedBackdropId &&
        other.separateDeviceBackdrops == separateDeviceBackdrops &&
        other.desktopBackdropId == desktopBackdropId &&
        other.mobileBackdropId == mobileBackdropId &&
        other.fit == fit &&
        other.alignment == alignment &&
        other.dimAmount == dimAmount &&
        other.blurAmount == blurAmount &&
        other.videoMuted == videoMuted;
  }

  @override
  int get hashCode => Object.hash(
    enabled,
    selectedBackdropId,
    separateDeviceBackdrops,
    desktopBackdropId,
    mobileBackdropId,
    fit,
    alignment,
    dimAmount,
    blurAmount,
    videoMuted,
  );
}

/// 单个上传失败条目;code 为后端稳定错误码(字符串数字)供界面映射文案。
class BackdropUploadFailure {
  const BackdropUploadFailure({required this.title, required this.code});

  final String title;
  final String code;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackdropUploadFailure &&
          other.title == title &&
          other.code == code;

  @override
  int get hashCode => Object.hash(title, code);
}

/// 清空结果反馈。
class BackdropClearResult {
  const BackdropClearResult({required this.removed, required this.failed});

  final int removed;
  final int failed;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BackdropClearResult &&
          other.removed == removed &&
          other.failed == failed;

  @override
  int get hashCode => Object.hash(removed, failed);
}

/// 应用背景库状态。
class AppBackdropState {
  const AppBackdropState({
    this.backdrops = const <AppBackdropAsset>[],
    this.settings = const AppBackdropSettings(),
    this.selectionTarget = AppBackdropSelectionTarget.desktop,
    this.isScanning = false,
    this.uploading = false,
    this.failedUploads = const <BackdropUploadFailure>[],
    this.clearResult,
    this.message,
  });

  final List<AppBackdropAsset> backdrops;
  final AppBackdropSettings settings;
  final AppBackdropSelectionTarget selectionTarget;
  final bool isScanning;

  /// 是否有上传批次进行中。
  final bool uploading;

  /// 最近一批上传失败的条目(标题+错误码),由界面映射文案。
  final List<BackdropUploadFailure> failedUploads;

  /// 最近一次清空结果(含部分失败)。
  final BackdropClearResult? clearResult;

  final AppBackdropMessage? message;

  /// 当前设备类别使用的背景素材 ID。
  String? get selectedBackdropId {
    return settings.selectedBackdropIdFor(selectionTarget);
  }

  AppBackdropAsset? get selectedBackdrop {
    final selectedId = selectedBackdropId;
    if (selectedId == null || selectedId.isEmpty) {
      return null;
    }
    for (final backdrop in backdrops) {
      if (backdrop.id == selectedId) {
        return backdrop;
      }
    }
    return null;
  }

  /// 当前是否存在已启用且可访问的背景素材。
  bool get hasActiveBackdrop {
    final selected = selectedBackdrop;
    return settings.enabled && selected != null && selected.isSelectable;
  }

  AppBackdropState copyWith({
    List<AppBackdropAsset>? backdrops,
    AppBackdropSettings? settings,
    AppBackdropSelectionTarget? selectionTarget,
    bool? isScanning,
    bool? uploading,
    List<BackdropUploadFailure>? failedUploads,
    bool clearUploadFailures = false,
    BackdropClearResult? clearResult,
    bool clearClearResult = false,
    AppBackdropMessage? message,
    bool clearMessage = false,
  }) {
    return AppBackdropState(
      backdrops: backdrops ?? this.backdrops,
      settings: settings ?? this.settings,
      selectionTarget: selectionTarget ?? this.selectionTarget,
      isScanning: isScanning ?? this.isScanning,
      uploading: uploading ?? this.uploading,
      failedUploads:
          clearUploadFailures
              ? const <BackdropUploadFailure>[]
              : failedUploads ?? this.failedUploads,
      clearResult: clearClearResult ? null : clearResult ?? this.clearResult,
      message: clearMessage ? null : message ?? this.message,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AppBackdropState &&
            _listEquals(other.backdrops, backdrops) &&
            other.settings == settings &&
            other.selectionTarget == selectionTarget &&
            other.isScanning == isScanning &&
            other.uploading == uploading &&
            _listEquals(other.failedUploads, failedUploads) &&
            other.clearResult == clearResult &&
            other.message == message;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(backdrops),
    settings,
    selectionTarget,
    isScanning,
    uploading,
    Object.hashAll(failedUploads),
    clearResult,
    message,
  );
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
