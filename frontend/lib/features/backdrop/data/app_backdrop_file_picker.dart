import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';

/// 选中的待上传背景文件,平台差异(Web 流式 / 桌面移动路径)收敛在此。
class BackdropPickedFile {
  const BackdropPickedFile({
    required this.name,
    required this.size,
    this.path,
    this.readStreamFactory,
  });

  /// 文件名(含扩展名)。
  final String name;

  /// 文件大小,单位字节。
  final int size;

  /// 本机绝对路径;仅桌面/移动可用。
  final String? path;

  /// 分块读取流工厂；每次上传尝试取新流，重试不消费旧订阅。
  final Stream<List<int>> Function()? readStreamFactory;

  Stream<List<int>>? get readStream => readStreamFactory?.call();

  /// 是否基于流上传(Web)。
  bool get isStreamBased => path == null || path!.isEmpty;

  /// 由系统拖放条目构造待上传文件；Web 保留 Blob 分块流，桌面使用真实路径。
  static Future<BackdropPickedFile> fromDroppedFile(XFile file) async {
    return BackdropPickedFile(
      name: file.name,
      size: await file.length(),
      path: isWebPlatform ? null : file.path,
      readStreamFactory: isWebPlatform ? file.openRead : null,
    );
  }
}

/// 背景素材文件选择器端口。
abstract class BackdropFilePicker {
  Future<List<BackdropPickedFile>> pick();
}

/// 默认实现:file_picker。Web 通过 readAsByteStream 流式读取，避免整载内存；
/// 桌面/移动由 file_picker 提供路径。
class DefaultBackdropFilePicker implements BackdropFilePicker {
  const DefaultBackdropFilePicker();

  static const List<String> allowedExtensions = backdropAllowedExtensions;

  @override
  Future<List<BackdropPickedFile>> pick() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
    );
    return Future.wait(
      files.map((file) async {
        final size = file.lengthSync() ?? await file.length() ?? 0;
        return BackdropPickedFile(
          name: file.name,
          size: size,
          path: isWebPlatform ? null : file.path,
          // Web 无本地路径，按分块流上传；桌面/移动直接用 MultipartFile.fromFile。
          readStreamFactory: isWebPlatform ? file.readAsByteStream : null,
        );
      }),
    );
  }
}
