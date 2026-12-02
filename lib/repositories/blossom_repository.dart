import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../models/blossom_media.dart';
import '../utils/utils.dart';

/// Signed kind-24242 authorization every Blossom call carries.
Future<Event?> blossomAuthEvent(String type, {String? hash}) {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return Event.genEvent(
    kind: EventKind.BLOSSOM_HTTP_AUTH,
    tags: [
      ['t', type],
      ['expiration', (now + 3600).toString()],
      if (hash != null) ['x', hash],
    ],
    content: '',
    signer: currentSigner,
  );
}

class BlossomRepository {
  // Uploads stream a whole file, so send gets far more room than connect.
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(minutes: 2),
    ),
  );

  Future<List<BlossomMedia>> fetchMediaList({
    required String serverUrl,
    required String pubkey,
    required Event authEvent,
  }) async {
    try {
      final baseUrl = serverUrl.endsWith('/') ? serverUrl : '$serverUrl/';
      final authBase64 = base64.encode(utf8.encode(authEvent.toJsonString()));

      final response = await _dio.get(
        '${baseUrl}list/$pubkey',
        options: Options(headers: {'Authorization': 'Nostr $authBase64'}),
      );

      if (response.statusCode == 200 && response.data is List) {
        return (response.data as List)
            .map((e) => BlossomMedia.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      return [];
    } catch (e) {
      lg.e('BlossomRepository.fetchMediaList from $serverUrl: $e');
      return [];
    }
  }

  Future<bool> deleteMedia({
    required String serverUrl,
    required String hash,
    required Event authEvent,
  }) async {
    try {
      final baseUrl = serverUrl.endsWith('/') ? serverUrl : '$serverUrl/';
      final authBase64 = base64.encode(utf8.encode(authEvent.toJsonString()));

      final response = await _dio.delete(
        '$baseUrl$hash',
        options: Options(headers: {'Authorization': 'Nostr $authBase64'}),
      );
      return response.statusCode == 200 || response.statusCode == 204;
    } catch (e) {
      lg.e('BlossomRepository.deleteMedia $hash from $serverUrl: $e');
      return false;
    }
  }

  Future<bool> mirrorMedia({
    required String serverUrl,
    required String sourceUrl,
    required Event authEvent,
  }) async {
    try {
      final baseUrl = serverUrl.endsWith('/') ? serverUrl : '$serverUrl/';
      final authBase64 = base64.encode(utf8.encode(authEvent.toJsonString()));

      final response = await _dio.put(
        '${baseUrl}mirror',
        data: jsonEncode({'url': sourceUrl}),
        options: Options(headers: {'Authorization': 'Nostr $authBase64'}),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e) {
      lg.e('BlossomRepository.mirrorMedia to $serverUrl: ${e.message}');
      return false;
    }
  }

  Future<bool> uploadMedia({
    required String serverUrl,
    required List<int> fileBytes,
    required String fileName,
    required String mimeType,
    required Event authEvent,
    void Function(int, int)? onProgress,
  }) async {
    try {
      final baseUrl = serverUrl.endsWith('/') ? serverUrl : '$serverUrl/';
      final authBase64 = base64.encode(utf8.encode(authEvent.toJsonString()));

      final response = await _dio.put(
        '${baseUrl}upload',
        data: Stream.fromIterable([fileBytes]),
        onSendProgress: onProgress,
        options: Options(
          headers: {
            'Authorization': 'Nostr $authBase64',
            'Content-Type': mimeType,
            'Content-Length': fileBytes.length.toString(),
          },
        ),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      lg.e('BlossomRepository.uploadMedia to $serverUrl: $e');
      return false;
    }
  }
}
