import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show VoidCallback, kIsWeb;

import '../models/disease_info.dart';

typedef TokenFetcher = Future<String?> Function();

class ApiAuthException implements Exception {
  final String message;
  const ApiAuthException(this.message);

  @override
  String toString() => message;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  // Default for Android emulator -> host localhost:8000; configurable in History
  String baseUrl = kIsWeb
      ? 'http://127.0.0.1:8000'
      : (Platform.isAndroid ? 'http://10.0.2.2:8000' : 'http://127.0.0.1:8000');

  TokenFetcher? _tokenFetcher;
  TokenFetcher? _tokenRefresher;
  VoidCallback? _onUnauthorized;

  final List<PredictionHistoryItem> _localHistory = [];
  final Map<int, Uint8List> _scannedImagesById = {};
  final Map<String, Uint8List> _scannedImagesByName = {};

  List<PredictionHistoryItem> get localHistory =>
      List.unmodifiable(_localHistory);

  void _saveScannedImage(int? predictionId, String filename, Uint8List bytes) {
    if (predictionId != null) {
      _scannedImagesById[predictionId] = bytes;
      try {
        final dir = Directory('${Directory.systemTemp.path}/canevision_scans');
        if (!dir.existsSync()) dir.createSync(recursive: true);
        File('${dir.path}/pred_$predictionId.jpg').writeAsBytesSync(bytes);
      } catch (_) {}
    }
    _scannedImagesByName[filename] = bytes;
  }

  Uint8List? getScannedImageBytes(int predictionId, String filename) {
    final byId = _scannedImagesById[predictionId];
    if (byId != null) return byId;

    try {
      final file =
          File('${Directory.systemTemp.path}/canevision_scans/pred_$predictionId.jpg');
      if (file.existsSync()) {
        final bytes = file.readAsBytesSync();
        _scannedImagesById[predictionId] = bytes;
        return bytes;
      }
    } catch (_) {}

    return _scannedImagesByName[filename];
  }

  void configureAuth({
    required TokenFetcher tokenFetcher,
    required TokenFetcher tokenRefresher,
    VoidCallback? onUnauthorized,
  }) {
    _tokenFetcher = tokenFetcher;
    _tokenRefresher = tokenRefresher;
    _onUnauthorized = onUnauthorized;
  }

  void clearAuth() {
    _tokenFetcher = null;
    _tokenRefresher = null;
    _onUnauthorized = null;
    _localHistory.clear();
  }

  void addLocalHistory(PredictionResult result) {
    _localHistory.insert(
      0,
      PredictionHistoryItem(
        id: DateTime.now().millisecondsSinceEpoch,
        imageName: result.imageName,
        predictedClass: result.predictedClass,
        confidence: result.confidence,
        modelName: result.modelName,
        createdAt: result.createdAt,
        isOfflineSample: !result.isLiveApi,
      ),
    );
  }

  Future<Map<String, dynamic>?> checkHealth() async {
    try {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 3);
      final req = await client.getUrl(Uri.parse('$baseUrl/health'));
      final res = await req.close().timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final body = await utf8.decodeStream(res);
        client.close();
        return jsonDecode(body) as Map<String, dynamic>;
      }
      client.close();
    } catch (_) {
      // Backend offline
    }
    return null;
  }

  Future<PredictionResult> predictLeaf({
    required Uint8List imageBytes,
    required String filename,
    bool explain = true,
  }) async {
    final token = await _tokenFetcher?.call();
    if (token == null || token.isEmpty) {
      throw const ApiAuthException('Authentication required. Please sign in.');
    }

    return _sendPredictRequest(
      imageBytes: imageBytes,
      filename: filename,
      explain: explain,
      token: token,
      allowRetry: true,
    );
  }

  Future<PredictionResult> _sendPredictRequest({
    required Uint8List imageBytes,
    required String filename,
    required bool explain,
    required String token,
    required bool allowRetry,
  }) async {
    final boundary =
        '----CaneVisionBoundary${DateTime.now().millisecondsSinceEpoch}';
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);

    try {
      final uri = Uri.parse('$baseUrl/predict?explain=$explain');
      final request = await client.postUrl(uri);
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );

      final builder = BytesBuilder();
      builder.add(utf8.encode('--$boundary\r\n'));
      builder.add(
        utf8.encode(
          'Content-Disposition: form-data; name="file"; filename="$filename"\r\n',
        ),
      );
      builder.add(utf8.encode('Content-Type: image/jpeg\r\n\r\n'));
      builder.add(imageBytes);
      builder.add(utf8.encode('\r\n--$boundary--\r\n'));

      request.add(builder.toBytes());
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final body = await utf8.decodeStream(response);

      if (response.statusCode == 200) {
        final jsonMap = jsonDecode(body) as Map<String, dynamic>;
        final result = PredictionResult.fromJson(jsonMap);
        _saveScannedImage(result.predictionId, filename, imageBytes);
        addLocalHistory(result);
        return result;
      }

      if (response.statusCode == 401) {
        if (allowRetry && _tokenRefresher != null) {
          final refreshed = await _tokenRefresher!.call();
          if (refreshed != null && refreshed.isNotEmpty) {
            return await _sendPredictRequest(
              imageBytes: imageBytes,
              filename: filename,
              explain: explain,
              token: refreshed,
              allowRetry: false,
            );
          }
        }
        _onUnauthorized?.call();
        throw const ApiAuthException(
          'Your session expired. Please sign in again.',
        );
      }

      throw HttpException('Prediction failed (${response.statusCode}): $body');
    } finally {
      client.close();
    }
  }

  Future<List<PredictionHistoryItem>> getPredictions({int limit = 50}) async {
    final token = await _tokenFetcher?.call();
    if (token == null || token.isEmpty) {
      return _localHistory;
    }

    return _fetchPredictions(limit: limit, token: token, allowRetry: true);
  }

  Future<List<PredictionHistoryItem>> _fetchPredictions({
    required int limit,
    required String token,
    required bool allowRetry,
  }) async {
    try {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 3);
      final req = await client.getUrl(
        Uri.parse('$baseUrl/predictions?limit=$limit'),
      );
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final res = await req.close().timeout(const Duration(seconds: 5));

      if (res.statusCode == 200) {
        final body = await utf8.decodeStream(res);
        client.close();
        final list = jsonDecode(body) as List<dynamic>;
        return list
            .map(
              (e) => PredictionHistoryItem.fromJson(e as Map<String, dynamic>),
            )
            .toList();
      }

      client.close();
      if (res.statusCode == 401) {
        if (allowRetry && _tokenRefresher != null) {
          final refreshed = await _tokenRefresher!.call();
          if (refreshed != null && refreshed.isNotEmpty) {
            return await _fetchPredictions(
              limit: limit,
              token: refreshed,
              allowRetry: false,
            );
          }
        }
        _onUnauthorized?.call();
      }
    } catch (_) {
      // Fallback to in-memory session history if server is offline
    }
    return _localHistory;
  }
}
