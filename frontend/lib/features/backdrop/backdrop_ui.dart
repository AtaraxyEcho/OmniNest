/// Backdrop 模块对其他 feature 的公开 UI 门面。
///
/// 其他模块只允许 import 本文件，不得直达 presentation/ 内部组件。
library;

export 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
export 'package:omninest/features/backdrop/domain/app_backdrop.dart';
export 'package:omninest/features/backdrop/domain/app_backdrop_policy.dart';
export 'package:omninest/features/backdrop/presentation/app_backdrop_image.dart';
export 'package:omninest/features/backdrop/presentation/app_backdrop_scene_scope.dart';
export 'package:omninest/features/backdrop/presentation/app_backdrop_settings_panel.dart';
export 'package:omninest/features/backdrop/presentation/app_backdrop_surface.dart';
export 'package:omninest/features/backdrop/presentation/backdrop_tile_preview.dart';
export 'package:omninest/features/backdrop/presentation/bundled_wallpaper_poster.dart';
export 'package:omninest/features/backdrop/presentation/live_aurora_backdrop.dart';
export 'package:omninest/features/backdrop/presentation/mobile_backdrop_controls.dart';
export 'package:omninest/features/backdrop/presentation/mobile_env_settings_sheet.dart';
