part of 'desktop_photo_viewer_page.dart';

PhotoItem _nextBrowsePhoto(
  List<PhotoItem> photos,
  int currentIndex,
  int delta,
) {
  final index = currentIndex < 0 ? 0 : currentIndex;
  return photos[(index + delta + photos.length) % photos.length];
}
