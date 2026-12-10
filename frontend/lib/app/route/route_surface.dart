import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/route/app_route_surface.dart';

/// 路由内容槽的环境底策略：壳层自持页与不透明沉浸页保留透明外观，其余按模块套环境面。
Widget routeSurface(String path, Widget child) {
  if (_shellOwnedPaths.contains(path) || _opaqueImmersivePaths.contains(path)) {
    // 跳过环境底时仍由当前路由面吸收空白区命中，防止外边距、加载态或错误占位点击
    // 穿透到 Navigator 底层的不可关闭 ModalBarrier 触发系统提示音。
    return MetaData(behavior: HitTestBehavior.opaque, child: child);
  }

  // 移动壳层按全局环境模式继承（媒体 ambient/阅读 focus/其余 utility）；
  // 桌面端保持原有语义：照片/阅读静态快照、影视与系统页实底
  // （影视不透明底同时规避 Impeller 合成对角亮缝）。
  return AppRouteSurface.environmental(
    owner: 'route:$path',
    routePath: path,
    child: child,
  );
}

const Set<String> _shellOwnedPaths = <String>{
  '/portal',
  '/library',
  '/files',
  '/music',
  '/reader',
  '/reader/bookshelf',
  '/search',
};

/// 自带不透明画布/纸色底的沉浸式路由，跳过外层 `RouteEnvironmentSurface`，
/// 避免转场每帧额外叠加主题色底、触发双重合成或误切全局背景策略导致闪屏。
const Set<String> _opaqueImmersivePaths = <String>{
  '/music/now-playing',
  '/video/:videoId/play',
  '/photos/:photoId',
  '/library/photo/:photoId',
  '/photos/slideshow',
  '/reader/items/:itemId/chapters/:chapterId',
  '/reader/comics/:itemId/read',
  '/reader/pdfs/:itemId/read',
};
