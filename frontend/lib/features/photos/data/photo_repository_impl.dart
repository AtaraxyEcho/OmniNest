import 'dart:typed_data';
import 'package:omninest/features/photos/data/photo_api.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/domain/photo_album.dart';
import 'package:omninest/features/photos/domain/photo_batch_task.dart';
import 'package:omninest/features/photos/domain/photo_batch_download_ticket.dart';
import 'package:omninest/features/photos/domain/photo_edit_version.dart';
import 'package:omninest/features/photos/domain/photo_group.dart';
import 'package:omninest/features/photos/domain/photo_relation.dart';
import 'package:omninest/features/photos/domain/photo_repository.dart';
import 'package:omninest/features/photos/domain/photo_share_link.dart';
import 'package:omninest/features/photos/domain/photo_timeline.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

/// 照片仓储实现
class PhotoRepositoryImpl implements PhotoRepository {
  const PhotoRepositoryImpl(this._api);

  final PhotoApi _api;

  @override
  Future<PhotoDashboard> dashboard() => _api.dashboard();

  @override
  Future<PhotoPage> listPhotos({
    String? query,
    int page = 0,
    int size = 50,
    String sort = 'createdAt,desc',
  }) => _api.listPhotos(query: query, page: page, size: size, sort: sort);

  @override
  Future<PhotoItem> getPhoto(String photoId) => _api.getPhoto(photoId);

  @override
  Future<void> movePhotoToTrash(String photoId) =>
      _api.movePhotoToTrash(photoId);

  @override
  Future<void> movePhotosToTrash(List<String> photoIds) =>
      _api.movePhotosToTrash(photoIds);

  @override
  Future<PhotoPage> listTrash({int page = 0, int size = 50}) =>
      _api.listTrash(page: page, size: size);

  @override
  Future<void> restorePhoto(String photoId) => _api.restorePhoto(photoId);

  @override
  Future<void> backfillGeocode(String photoId) => _api.backfillGeocode(photoId);

  @override
  Future<TaskSubmission> purgePhoto(String photoId, {bool cascade = false}) =>
      _api.purgePhoto(photoId, cascade: cascade);

  @override
  Future<TaskSubmission> purgeTrash() => _api.purgeTrash();

  @override
  Future<PhotoEditVersion> applyEditedImage(String photoId, Uint8List bytes) =>
      _api.applyEditedImage(photoId, bytes);

  @override
  Future<List<PhotoItem>> listByTag(String tag) => _api.listByTag(tag);

  @override
  Future<PhotoPage> listByTagPage(String tag, {int page = 0, int size = 50}) =>
      _api.listByTagPage(tag, page: page, size: size);

  @override
  Future<PhotoPage> listFavorites({
    String? query,
    int page = 0,
    int size = 50,
    String sort = 'createdAt,desc',
  }) => _api.listFavorites(query: query, page: page, size: size, sort: sort);

  @override
  Future<PhotoPage> listByPeriod({
    required int year,
    required int month,
    int page = 0,
    int size = 50,
    String sort = 'dateTaken,desc',
  }) => _api.listByPeriod(
    year: year,
    month: month,
    page: page,
    size: size,
    sort: sort,
  );

  @override
  Future<void> addFavorite(String photoId) => _api.addFavorite(photoId);

  @override
  Future<PhotoPage> listAlbumCandidates({
    required String albumId,
    int page = 0,
    int size = 50,
  }) => _api.listAlbumCandidates(albumId: albumId, page: page, size: size);

  @override
  Future<void> removeFavorite(String photoId) => _api.removeFavorite(photoId);

  @override
  Future<List<PhotoAlbum>> listAlbums() => _api.listAlbums();

  @override
  Future<PhotoAlbumPage> listAlbumsPage({int page = 0, int size = 50}) =>
      _api.listAlbumsPage(page: page, size: size);

  @override
  Future<PhotoAlbum> createAlbum({required String name, String? description}) =>
      _api.createAlbum(name: name, description: description);

  @override
  Future<PhotoAlbumDetail> getAlbumDetail(String albumId) =>
      _api.getAlbumDetail(albumId);

  @override
  Future<PhotoPage> listAlbumPhotos({
    required String albumId,
    int page = 0,
    int size = 50,
  }) => _api.listAlbumPhotos(albumId: albumId, page: page, size: size);

  @override
  Future<PhotoAlbum> updateAlbum({
    required String albumId,
    String? name,
    String? description,
  }) =>
      _api.updateAlbum(albumId: albumId, name: name, description: description);

  @override
  Future<void> deleteAlbum(String albumId) => _api.deleteAlbum(albumId);

  @override
  Future<void> addPhotosToAlbum({
    required String albumId,
    required List<String> photoIds,
  }) => _api.addPhotosToAlbum(albumId: albumId, photoIds: photoIds);

  @override
  Future<void> removePhotoFromAlbum({
    required String albumId,
    required String photoId,
  }) => _api.removePhotoFromAlbum(albumId: albumId, photoId: photoId);

  @override
  Future<PhotoScanJob> triggerScan() => _api.triggerScan();

  @override
  Future<PhotoScanJob> getScanStatus(String jobId) => _api.getScanStatus(jobId);

  @override
  @override
  Future<String> regenerateThumbnails() => _api.regenerateThumbnails();

  @override
  Future<PhotoTimelinePage> getTimeline({int page = 0, int size = 50}) =>
      _api.getTimeline(page: page, size: size);

  @override
  Future<PhotoRelationGraph> getRelationGraph() => _api.getRelationGraph();

  @override
  Future<PhotoGroupPage> getGroups(
    String by, {
    int page = 0,
    int size = 50,
    DateTime? startDate,
    DateTime? endDate,
  }) => _api.getGroups(
    by,
    page: page,
    size: size,
    startDate: startDate,
    endDate: endDate,
  );

  @override
  Future<PhotoPage> listByLocationPage(
    String location, {
    int page = 0,
    int size = 50,
    DateTime? startDate,
    DateTime? endDate,
  }) => _api.listByLocationPage(
    location,
    page: page,
    size: size,
    startDate: startDate,
    endDate: endDate,
  );

  @override
  Future<void> addTag(String photoId, String tag) => _api.addTag(photoId, tag);

  @override
  Future<void> removeTag(String photoId, String tag) =>
      _api.removeTag(photoId, tag);

  @override
  Future<List<String>> listTags() => _api.listTags();

  @override
  Future<PhotoBatchTask> createBatchTask({
    required String taskType,
    required List<String> photoIds,
    Map<String, dynamic>? params,
  }) => _api.createBatchTask(
    taskType: taskType,
    photoIds: photoIds,
    params: params,
  );

  @override
  Future<PhotoBatchTask> getBatchTask(String taskId) =>
      _api.getBatchTask(taskId);

  @override
  Future<PhotoBatchDownloadTicket> getBatchDownloadTicket(String taskId) =>
      _api.getBatchDownloadTicket(taskId);

  @override
  Future<void> downloadBatchArchive(
    PhotoBatchDownloadTicket ticket,
    String destinationPath,
  ) => _api.downloadBatchArchive(ticket, destinationPath);

  @override
  Future<void> downloadPhotoFile({
    required String url,
    required int sizeBytes,
    required String destinationPath,
  }) => _api.downloadPhotoFile(
    url: url,
    sizeBytes: sizeBytes,
    destinationPath: destinationPath,
  );

  @override
  Future<PhotoEditVersion> applyEdit(
    String photoId,
    String editType,
    Map<String, dynamic> editParams,
  ) => _api.applyEdit(photoId, editType, editParams);

  @override
  Future<List<PhotoEditVersion>> listVersions(String photoId) =>
      _api.listVersions(photoId);

  @override
  Future<void> revertToVersion(String photoId, String versionId) =>
      _api.revertToVersion(photoId, versionId);

  @override
  Future<void> revertToOriginal(String photoId) =>
      _api.revertToOriginal(photoId);

  @override
  Future<PhotoShareLink> createAlbumShare(
    String albumId, {
    String? password,
    DateTime? expiresAt,
    int? maxAccessCount,
  }) => _api.createAlbumShare(
    albumId,
    password: password,
    expiresAt: expiresAt,
    maxAccessCount: maxAccessCount,
  );

  @override
  Future<List<PhotoShareLink>> listAlbumShares(String albumId) =>
      _api.listAlbumShares(albumId);

  @override
  Future<void> revokeAlbumShare(String shareId) =>
      _api.revokeAlbumShare(shareId);

  @override
  Future<int> revokeAllAlbumShares(String albumId) =>
      _api.revokeAllAlbumShares(albumId);

  @override
  Future<int> revokeAllPhotoShares(String photoId) =>
      _api.revokeAllPhotoShares(photoId);

  @override
  Future<PhotoShareLink> createPhotoShare(
    String photoId, {
    String? password,
    DateTime? expiresAt,
    int? maxAccessCount,
    bool includeLocation = true,
    bool originalQuality = true,
  }) => _api.createPhotoShare(
    photoId,
    password: password,
    expiresAt: expiresAt,
    maxAccessCount: maxAccessCount,
    includeLocation: includeLocation,
    originalQuality: originalQuality,
  );

  @override
  Future<PhotoShareLink> updatePhotoShare(
    String shareId, {
    String? password,
    DateTime? expiresAt,
    int? maxAccessCount,
    required bool includeLocation,
    required bool originalQuality,
  }) => _api.updatePhotoShare(
    shareId,
    password: password,
    expiresAt: expiresAt,
    maxAccessCount: maxAccessCount,
    includeLocation: includeLocation,
    originalQuality: originalQuality,
  );

  @override
  Future<List<PhotoShareLink>> listPhotoShares(String photoId) =>
      _api.listPhotoShares(photoId);

  @override
  Future<String> authorizeSharedPhoto(String token, {String? password}) =>
      _api.authorizeSharedPhoto(token, password: password);

  @override
  Future<PhotoItem> accessSharedPhoto(
    String token, {
    required String sessionToken,
  }) => _api.accessSharedPhoto(token, sessionToken: sessionToken);

  @override
  Future<String> authorizeSharedAlbum(String token, {String? password}) =>
      _api.authorizeSharedAlbum(token, password: password);

  @override
  Future<PhotoSharedAlbum> accessSharedAlbum(
    String token, {
    required String sessionToken,
    int page = 0,
    int size = 50,
  }) => _api.accessSharedAlbum(
    token,
    sessionToken: sessionToken,
    page: page,
    size: size,
  );

  @override
  Future<String> reanalyzeLibrary() => _api.reanalyzeLibrary();
}
