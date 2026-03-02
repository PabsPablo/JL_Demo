import 'dart:convert';
import 'package:http/http.dart' as http;

enum RequestMethod { get, post, put, delete }

/// Simple wrapper for file uploads so repositories don't need to
/// import `package:http` directly.
class UploadFile {
  final String fieldName;
  final List<int> bytes;
  final String filename;
  const UploadFile({
    required this.fieldName,
    required this.bytes,
    required this.filename,
  });
}

class HttpService {
  late http.Client client;
  HttpService() : client = http.Client();

  void dispose() {
    client.close();
  }

  /// Standard JSON or form-encoded request.
  /// Set [isFormData] to true for application/x-www-form-urlencoded body.
  Future<http.Response> request({
    required RequestMethod method,
    required String url,
    String? token = '',
    Map<String, dynamic>? body,
    bool isFormData = false,
  }) async {
    try {
      http.Response response;

      final uri = Uri.parse(url);
      final headers = <String, String>{
        'Accept': '*/*',
        if (!isFormData) 'Content-Type': 'application/json; charset=UTF-8',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

      final encodedBody = isFormData
          ? body?.map((k, v) => MapEntry(k, v.toString()))
          : jsonEncode(body);

      //HTTP
      switch (method) {
        case RequestMethod.get:
          response = await client.get(uri, headers: headers);
        case RequestMethod.post:
          response = await client.post(
            uri,
            body: encodedBody,
            headers: headers,
          );
        case RequestMethod.put:
          response = await client.put(uri, body: encodedBody, headers: headers);
        case RequestMethod.delete:
          response = await client.delete(uri, headers: headers);
      }

      return response;
    } catch (e) {
      rethrow;
    }
  }

  /// Multipart POST request for file uploads.
  /// [fields] are the text fields, [files] are the file attachments.
  Future<http.Response> multipartRequest({
    required String url,
    String? token = '',
    Map<String, String> fields = const {},
    List<UploadFile> files = const [],
  }) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(url));

      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      request.fields.addAll(fields);
      for (final file in files) {
        request.files.add(
          http.MultipartFile.fromBytes(
            file.fieldName,
            file.bytes,
            filename: file.filename,
          ),
        );
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      return response;
    } catch (e) {
      rethrow;
    }
  }
}
