import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:http/http.dart' as http;

import 'listing_draft.dart';

/// Handles the Express API contract. Only the backend talks to Groq.
class ListingAiApi {
  ListingAiApi(String origin) : _endpoint = _resolve(origin);

  final Uri _endpoint;

  static Uri _resolve(String origin) {
    final base = Uri.tryParse(origin.trim());
    if (base == null ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        (base.path.isNotEmpty && base.path != '/')) {
      throw const DraftIssue(
        'The listing server is not configured. You can enter details manually.',
      );
    }

    // The only HTTP exception is an explicitly selected local debug session.
    final local = kDebugMode &&
        base.scheme == 'http' &&
        base.host == '127.0.0.1' &&
        base.port == 5000;
    if (base.scheme != 'https' && !local) {
      throw const DraftIssue('A secure listing server connection is required.');
    }
    return base.replace(path: '/api/ai/generate-listing');
  }

  static const _invalid = DraftIssue(
    'The listing server returned an incomplete draft. Try again or type the details.',
  );

  static const appCheckIssue = DraftIssue(
    'App verification failed. Check Firebase App Check or type the details.',
  );

  static const authIssue = DraftIssue(
    'Your sign-in could not be verified. Sign in again and retry.',
  );

  static DraftIssue _failure(int status, Object? message) {
    switch (status) {
      case 401:
        // Both Phase 4 middlewares use 401. Match only the known messages.
        if (message == 'App Check token required' ||
            message == 'Invalid App Check token') {
          return appCheckIssue;
        }
        return authIssue;
      case 403:
        return const DraftIssue('This app cannot access the listing server.');
      case 400:
      case 413:
      case 415:
        return const DraftIssue(
          'The server could not accept these photos. Try one smaller photo.',
        );
      case 404:
        return const DraftIssue('Listing service not found. Check the server URL.');
      case 429:
        if (message == 'Daily AI limit reached') {
          return const DraftIssue(
            'The daily AI limit has been reached. Enter the details manually.',
          );
        }
        return const DraftIssue(
          'AI request limit reached. Try later or enter the details manually.',
        );
      case 502:
      case 503:
      case 504:
        return const DraftIssue(
          'AI could not generate a draft. Try later or type the details.',
        );
      default:
        return const DraftIssue(
          'The listing server could not complete the request. Try again later.',
        );
    }
  }

  Future<ListingDraft> generate({
    required http.Client client,
    required List<Uint8List> images,
    required String idToken,
    required String appCheckToken,
  }) async {
    if (idToken.trim().isEmpty) throw authIssue;
    if (appCheckToken.trim().isEmpty) throw appCheckIssue;
    if (images.isEmpty || images.length > 2) {
      throw const DraftIssue('Choose one or two photos.');
    }

    final request = http.MultipartRequest('POST', _endpoint)
      ..followRedirects = false
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $idToken'
      ..headers['X-Firebase-AppCheck'] = appCheckToken;

    // Multer expects repeated "images" parts. Let http set the boundary.
    for (var i = 0; i < images.length; i++) {
      final bytes = images[i];
      if (bytes.isEmpty || bytes.lengthInBytes >= 3 * 1024 * 1024) {
        throw const DraftIssue('Try a smaller photo or crop it more closely.');
      }
      request.files.add(
        http.MultipartFile.fromBytes(
          'images',
          bytes,
          filename: 'item-${i + 1}.png',
          contentType: http.MediaType('image', 'png'),
        ),
      );
    }

    final response = await client.send(request);
    final status = response.statusCode;
    if (kDebugMode) debugPrint('LostLoop AI | HTTP $status');

    // Bound even a malformed or non-JSON response. Never display a raw body.
    final body = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      if (body.length + chunk.length > 32768) {
        throw status == 200 ? _invalid : _failure(status, null);
      }
      body.add(chunk);
    }

    final Object? envelope;
    try {
      envelope = jsonDecode(utf8.decode(body.takeBytes()));
    } on FormatException {
      throw status == 200 ? _invalid : _failure(status, null);
    }

    if (status != 200) {
      final message = envelope is Map<String, dynamic> ? envelope['message'] : null;
      throw _failure(status, message);
    }
    if (envelope is! Map<String, dynamic> || envelope['success'] != true) {
      throw _invalid;
    }
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) throw _invalid;
    // Keep LostLoop's category, status and personal information checks.
    return ListingDraft.parse(jsonEncode(data));
  }
}
