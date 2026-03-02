import 'dart:convert';

import '../globals.dart';
import '../services/http_service.dart';

class GeoInfoException implements Exception {
  final String message;
  GeoInfoException(this.message);

  @override
  String toString() => message;
}

class GeoInfoRepository {
  final HttpService _httpService;

  GeoInfoRepository({HttpService? httpService})
    : _httpService = httpService ?? HttpService();

  Future<Map<String, dynamic>> fetchGeoInfo({String? ipAddress}) async {
    try {
      final queryIp = ipAddress?.trim();
      final url = (queryIp == null || queryIp.isEmpty)
          ? 'https://ipinfo.io/geo'
          : 'https://ipinfo.io/$queryIp/geo';

      final response = await _httpService.request(
        method: RequestMethod.get,
        url: url,
      );

      if (response.statusCode != 200) {
        throw GeoInfoException(
          'Failed to load geo info (${response.statusCode}).',
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw GeoInfoException('Unexpected API response format.');
      }

      return decoded;
    } on GeoInfoException {
      rethrow;
    } catch (_) {
      throw GeoInfoException(
        'Unable to fetch geo info. Check your connection and try again.',
      );
    }
  }

  Future<Map<String, dynamic>> saveGeoInfoHistory({
    required String ipAddress,
    required Map<String, dynamic> geoInfo,
    String? token,
  }) async {
    try {
      final response = await _httpService.request(
        method: RequestMethod.post,
        url: '$appDomain/api/geo-info-history',
        token: token,
        body: {'ip': ipAddress, 'geo_info': geoInfo},
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw GeoInfoException(
          'Failed to save geo history (${response.statusCode}).',
        );
      }

      if (response.body.isEmpty) {
        return <String, dynamic>{};
      }

      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      return <String, dynamic>{'data': decoded};
    } on GeoInfoException {
      rethrow;
    } catch (_) {
      throw GeoInfoException('Unable to save geo history.');
    }
  }

  Future<List<String>> fetchGeoInfoHistory({String? token}) async {
    print("Get History");
    try {
      final response = await _httpService.request(
        method: RequestMethod.get,
        url: '$appDomain/api/geo-info-history',
        token: token,
      );

      print("History Response: ${response.statusCode}, Body: ${response.body}");

      if (response.statusCode != 200) {
        throw GeoInfoException(
          'Failed to load geo history (${response.statusCode}).',
        );
      }

      if (response.body.isEmpty) {
        return <String>[];
      }

      final decoded = jsonDecode(response.body);
      final ips = _extractHistoryIps(decoded);
      return ips.toSet().toList();
    } on GeoInfoException {
      rethrow;
    } catch (_) {
      throw GeoInfoException('Unable to load geo history.');
    }
  }

  List<String> _extractHistoryIps(dynamic payload) {
    final ips = <String>[];

    void addIp(dynamic value) {
      final ip = value?.toString().trim();
      if (ip != null && ip.isNotEmpty) {
        ips.add(ip);
      }
    }

    void walk(dynamic node) {
      if (node == null) return;

      if (node is String) {
        addIp(node);
        return;
      }

      if (node is List) {
        for (final item in node) {
          walk(item);
        }
        return;
      }

      if (node is Map) {
        addIp(node['ip']);
        addIp(node['ip_address']);
        addIp(node['ipAddress']);

        final geoInfo = node['geo_info'] ?? node['geoInfo'];
        if (geoInfo is Map) {
          addIp(geoInfo['ip']);
          addIp(geoInfo['ip_address']);
          addIp(geoInfo['ipAddress']);
        }

        for (final key in const [
          'data',
          'history',
          'items',
          'results',
          'geoInfoHistory',
          'geo_info_history',
        ]) {
          if (node[key] != null) {
            walk(node[key]);
          }
        }
      }
    }

    walk(payload);
    return ips;
  }

  Future<void> deleteGeoInfoHistory({
    required String ipAddress,
    String? token,
  }) async {
    try {
      final encodedIp = Uri.encodeComponent(ipAddress);
      final response = await _httpService.request(
        method: RequestMethod.delete,
        url: '$appDomain/api/geo-info-history/$encodedIp',
        token: token,
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw GeoInfoException(
          'Failed to delete geo history (${response.statusCode}).',
        );
      }
    } on GeoInfoException {
      rethrow;
    } catch (_) {
      throw GeoInfoException('Unable to delete geo history item.');
    }
  }

  void dispose() {
    _httpService.dispose();
  }
}
