import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:http/http.dart' as http;

import 'listing_ai_api.dart';
import 'listing_draft.dart';

/// Only called by Generate details. This class cannot publish a listing.
class ListingAiService {
  static const _origin = String.fromEnvironment(
      'LOSTLOOP_API_ORIGIN',
    defaultValue: 'https://lost-loop-backend.vercel.app',
  );
  static const _tokenTimeout = Duration(seconds: 12);
  static const _requestTimeout = Duration(seconds: 45);

  http.Client? _active;

  // Close this screen's connection. The server may already have received it.
  void cancel() {
    final client = _active;
    _active = null;
    client?.close();
  }

  // Re-encode a bounded copy so the AI receives pixels
  // without EXIF or GPS.
  static Future<Uint8List> _pixels(File file) async {
    if (await file.length() > 12 * 1024 * 1024) {
      throw const DraftIssue(
        'This photo is too large. Choose a smaller photo.',
      );
    }

    final buffer = await ui.ImmutableBuffer.fromUint8List(
      await file.readAsBytes(),
    );

    try {
      final source = await ui.ImageDescriptor.encoded(buffer);

      try {
        final longest = math.max(
          source.width,
          source.height,
        );

        final scale = math.min(1.0, 640 / longest);

        final codec = await source.instantiateCodec(
          targetWidth: math.max(
            1,
            (source.width * scale).round(),
          ),
          targetHeight: math.max(
            1,
            (source.height * scale).round(),
          ),
        );

        try {
          final image = (await codec.getNextFrame()).image;

          try {
            final data = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );

            if (data == null) {
              throw const DraftIssue(
                'This image could not be read. Try another photo.',
              );
            }

            return data.buffer.asUint8List(
              data.offsetInBytes,
              data.lengthInBytes,
            );
          } finally {
            image.dispose();
          }
        } finally {
          codec.dispose();
        }
      } finally {
        source.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  Future<ListingDraft> generate(
      List<File> photos, {
        required bool Function() isCurrent,
      }) async {
    if (photos.isEmpty || photos.length > 2) {
      throw const DraftIssue('Choose one or two photos.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const DraftIssue('Sign in to generate a listing.');
    }

    void verify() {
      if (!isCurrent() || FirebaseAuth.instance.currentUser?.uid != user.uid) {
        throw const DraftIssue('The draft request was cancelled.');
      }
    }

    var stage = 'configuration';
    try {
      verify();
      final api = ListingAiApi(_origin);
      stage = 'photo preparation';
      final images = <Uint8List>[];
      for (final file in photos) {
        images.add(await _pixels(file));
        verify();
      }

      stage = 'sign-in';
      final idToken = await user.getIdToken().timeout(_tokenTimeout);
      verify();
      if (idToken == null || idToken.isEmpty) throw ListingAiApi.authIssue;

      stage = 'App Check';
      final appToken = await FirebaseAppCheck.instance
          .getToken()
          .timeout(_tokenTimeout);
      verify();
      if (appToken == null || appToken.isEmpty) {
        throw ListingAiApi.appCheckIssue;
      }

      stage = 'listing request';
      final client = http.Client();
      _active = client;
      try {
        final draft = await api
            .generate(
          client: client,
          images: images,
          idToken: idToken,
          appCheckToken: appToken,
        )
            .timeout(_requestTimeout);
        verify();
        if (kDebugMode) debugPrint('LostLoop AI | Draft validated');
        return draft;
      } finally {
        // A previous request must never close the next request's client.
        if (identical(_active, client)) cancel();
      }
    } on DraftIssue {
      if (kDebugMode) debugPrint('LostLoop AI | Draft stopped at $stage');
      rethrow;
    } catch (error) {
      // No credentials, file paths, response bodies or user data in logs.
      if (kDebugMode) {
        debugPrint('LostLoop AI | $stage failed (${error.runtimeType})');
      }
      verify();
      if (error is TimeoutException) {
        throw const DraftIssue(
          'Generating details took too long. Retry or enter them manually.',
        );
      }
      if (error is FileSystemException) {
        throw const DraftIssue('Photo unavailable. Remove it and select it again.');
      }
      if (error is FirebaseAuthException && error.code == 'network-request-failed') {
        throw const DraftIssue('Check your internet connection and try again.');
      }
      if (stage == 'sign-in') throw ListingAiApi.authIssue;
      if (stage == 'App Check') throw ListingAiApi.appCheckIssue;
      if (stage == 'photo preparation') {
        throw const DraftIssue('Could not read this photo. Try a different one.');
      }
      if (error is http.ClientException ||
          error is SocketException ||
          error is HandshakeException ||
          error is HttpException) {
        throw const DraftIssue(
          'Cannot reach the listing server. Check the connection and try again.',
        );
      }
      throw const DraftIssue(
        'AI is unavailable. Retry or enter the details manually.',
      );
    }
  }
}
