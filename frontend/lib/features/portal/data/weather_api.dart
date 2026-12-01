import 'package:dio/dio.dart';
import 'package:omninest/core/errors/envelope_guard.dart';
import 'package:omninest/core/network/api_client.dart';

class WeatherCitySuggestion {
  const WeatherCitySuggestion({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.id,
    this.adm2,
    this.adm1,
    this.country,
  });

  final String? id;
  final String name;
  final String? adm2;
  final String? adm1;
  final String? country;
  final double latitude;
  final double longitude;
}

/// 天气与定位上报 API。
class WeatherApi {
  WeatherApi(this._client)
    : _geocodingClient = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
          sendTimeout: const Duration(seconds: 4),
        ),
      );

  final ApiClient _client;
  final Dio _geocodingClient;

  /// 释放独立的地理编码 Dio 连接池。
  void close() {
    _geocodingClient.close();
  }

  /// 优先请求后端代理 `/api/v1/weather/cities?q=&limit=10` 解析 `WeatherCityDto`，
  /// 避免纯内网环境直连 Open-Meteo 失败；仅当旧服务端不支持该接口（404/405/501）时回退。
  Future<List<WeatherCitySuggestion>> searchCities(
    String query, {
    required String language,
    int limit = 10,
    CancelToken? cancelToken,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const <WeatherCitySuggestion>[];
    }
    try {
      final response = await _client.dio.get<Map<String, dynamic>>(
        '/weather/cities',
        queryParameters: {'q': trimmed, 'limit': limit},
        cancelToken: cancelToken,
      );
      final status = response.statusCode;
      if (status == 404 || status == 405 || status == 501) {
        return await _searchCitiesOpenMeteo(
          trimmed,
          language: language,
          cancelToken: cancelToken,
        );
      }
      final envelope = response.data;
      ensureEnvelopeSuccess(envelope, fallbackMessage: '城市搜索失败');
      final data = envelope!['data'];
      if (data is List) {
        return _parseProxyCities(data);
      }
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) {
        rethrow;
      }
      final status = error.response?.statusCode;
      if (status != 404 && status != 405 && status != 501) {
        rethrow;
      }
      return _searchCitiesOpenMeteo(
        trimmed,
        language: language,
        cancelToken: cancelToken,
      );
    }
    return const <WeatherCitySuggestion>[];
  }

  List<WeatherCitySuggestion> _parseProxyCities(List<dynamic> rows) {
    return rows
        .whereType<Map>()
        .map((row) {
          final rawName = row['name']?.toString().trim() ?? '';
          final adm2 = row['adm2']?.toString().trim();
          final adm1 = row['adm1']?.toString().trim();
          final country = row['country']?.toString().trim();
          final id = row['id']?.toString().trim();
          final lat = _parseCoordinate(row['lat']);
          final lon = _parseCoordinate(row['lon']);
          if (rawName.isEmpty || lat == null || lon == null) {
            return null;
          }
          final parts = <String>[rawName];
          if (adm2 != null && adm2.isNotEmpty && !parts.contains(adm2)) {
            parts.add(adm2);
          }
          if (adm1 != null && adm1.isNotEmpty && !parts.contains(adm1)) {
            parts.add(adm1);
          }
          if (country != null &&
              country.isNotEmpty &&
              !parts.contains(country)) {
            parts.add(country);
          }
          return WeatherCitySuggestion(
            id: id?.isEmpty == true ? null : id,
            name: parts.join(', '),
            adm2: adm2?.isEmpty == true ? null : adm2,
            adm1: adm1?.isEmpty == true ? null : adm1,
            country: country?.isEmpty == true ? null : country,
            latitude: lat,
            longitude: lon,
          );
        })
        .whereType<WeatherCitySuggestion>()
        .toList(growable: false);
  }

  double? _parseCoordinate(Object? raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim());
    return null;
  }

  /// 旧版服务端无 `/weather/cities` 代理时的 Open-Meteo 兜底。
  Future<List<WeatherCitySuggestion>> _searchCitiesOpenMeteo(
    String query, {
    required String language,
    CancelToken? cancelToken,
  }) async {
    final response = await _geocodingClient.get<Map<String, dynamic>>(
      'https://geocoding-api.open-meteo.com/v1/search',
      queryParameters: {
        'name': query,
        'count': 6,
        'language': language,
        'format': 'json',
      },
      cancelToken: cancelToken,
    );
    final rows = response.data?['results'];
    if (rows is! List) return const <WeatherCitySuggestion>[];
    return rows
        .whereType<Map>()
        .map((row) {
          final name = row['name']?.toString() ?? '';
          final region = row['admin1']?.toString();
          final country = row['country']?.toString();
          final latitude = row['latitude'];
          final longitude = row['longitude'];
          if (name.isEmpty || latitude is! num || longitude is! num) {
            return null;
          }
          return WeatherCitySuggestion(
            name: [
              name,
              if (region != null && region.isNotEmpty && region != name) region,
              if (country != null && country.isNotEmpty) country,
            ].join(', '),
            adm1: region,
            country: country,
            latitude: latitude.toDouble(),
            longitude: longitude.toDouble(),
          );
        })
        .whereType<WeatherCitySuggestion>()
        .toList(growable: false);
  }

  /// 查询实时天气；网关或业务信封不完整时返回 null，由调用方回退空天气。
  Future<Map<String, dynamic>?> fetchRealtime({String? location}) async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/weather/realtime',
      queryParameters: {if (location != null) 'location': location},
    );
    if (response.statusCode != 200 || response.data == null) {
      return null;
    }
    final envelope = response.data!;
    if (envelope['code'] != 200 || envelope['data'] is! Map) {
      return null;
    }
    return (envelope['data'] as Map).cast<String, dynamic>();
  }

  /// 上报当前设备位置，供其他设备复用天气位置。
  Future<void> reportLocation({
    required double latitude,
    required double longitude,
    required String source,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/weather/location',
      data: {'latitude': latitude, 'longitude': longitude, 'source': source},
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '位置上报失败');
  }
}
