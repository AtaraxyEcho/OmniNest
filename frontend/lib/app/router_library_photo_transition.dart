part of 'router.dart';

GoRoute _libraryPhotoViewerRoute() {
  return GoRoute(
    path: 'photo/:photoId',
    parentNavigatorKey: rootNavigatorKey,
    pageBuilder: (context, state) {
      final photoId = state.pathParameters['photoId']!;
      return _immersiveTransitionPage(
        context,
        state,
        routeSurface('/photos/:photoId', _buildPhotoViewerContent(state)),
        duration: DesktopMotion.photoViewerEnter,
        photoTransitionId: photoId,
      );
    },
  );
}

/// 路径参数变化时按 photoId 重建查看器，避免复用上一张照片的页面状态。
Widget _buildPhotoViewerContent(GoRouterState state) {
  final photoId = state.pathParameters['photoId']!;
  return DesktopFormSwitch(
    desktop: DesktopPhotoViewerPage(
      key: ValueKey<String>('desktop-photo-viewer-$photoId'),
      photoId: photoId,
    ),
    mobile: PhotoDetailPage(
      key: ValueKey<String>('mobile-photo-detail-$photoId'),
      photoId: photoId,
    ),
  );
}
