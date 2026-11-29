part of 'photo_api.dart';

extension PhotoApiLocations on PhotoApi {
  Future<PhotoGroupPage> getGroups(
    String by, {
    int page = 0,
    int size = 50,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/groups/page',
      queryParameters: {
        'by': by,
        'page': page,
        'size': size,
        if (startDate != null)
          'startDate': startDate.toIso8601String().split('T').first,
        if (endDate != null)
          'endDate': endDate.toIso8601String().split('T').first,
      },
    );
    return PhotoGroupPage.fromJson(parseData(response.data));
  }

  Future<PhotoPage> listByLocationPage(
    String location, {
    int page = 0,
    int size = 50,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/locations/page',
      queryParameters: {
        'location': location,
        'page': page,
        'size': size,
        if (startDate != null)
          'startDate': startDate.toIso8601String().split('T').first,
        if (endDate != null)
          'endDate': endDate.toIso8601String().split('T').first,
      },
    );
    return PhotoPage.fromJson(parseData(response.data));
  }
}
