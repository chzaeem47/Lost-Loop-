import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;

import '../features/activity/bookmark.dart';
import '../features/activity/match_card.dart';
import 'firebase_options.dart';

final alerts = FlutterLocalNotificationsPlugin();
const alertSettings = InitializationSettings(
  android: AndroidInitializationSettings('ic_stat_lostloop'),
);
int alertId(String id) => int.parse(id.substring(0, 7), radix: 16);

Future<Map<String, dynamic>?> previewFor(String uid, String id) async {
  try {
    return (await userEntries(uid, 'matchInbox').doc(id).get().timeout(const Duration(seconds: 4)))
        .data();
  } catch (_) {
    return null;
  }
}

Future<ByteArrayAndroidBitmap?> _thumbnail(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host != 'res.cloudinary.com' ||
      !uri.path.contains('/image/upload/'))
    return null;
  final client = http.Client();
  try {
    final thumb = url.replaceFirst('/image/upload/', '/image/upload/c_fill,w_180,h_180,f_jpg/');
    final res = await client
        .send(http.Request('GET', Uri.parse(thumb))..followRedirects = false)
        .timeout(const Duration(seconds: 2));
    if (res.statusCode != 200 || (res.contentLength ?? 0) > 250000) return null;
    final bytes = <int>[];
    await for (final chunk in res.stream.timeout(const Duration(seconds: 2))) {
      if (bytes.length + chunk.length > 250000) return null;
      bytes.addAll(chunk);
    }
    return bytes.isEmpty ? null : ByteArrayAndroidBitmap.fromBase64String(base64Encode(bytes));
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

@pragma('vm:entry-point')
Future<void> handleMatchBackground(RemoteMessage message) async {
  final d = message.data;
  final id = d['matchId'], uid = d['recipientUid'];
  if (message.notification != null ||
      d['kind'] != 'listing_match' ||
      uid is! String ||
      id is! String ||
      !RegExp(r'^[a-f0-9]{64}$').hasMatch(id))
    return;
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (FirebaseAuth.instance.currentUser?.uid != uid) return;
  await alerts.initialize(alertSettings);
  final preview = await previewFor(uid, id) ?? <String, dynamic>{};
  if (preview['read'] == true) return;
  final photo = await _thumbnail(preview['photo'] ?? '');
  final body = preview.isEmpty
      ? 'Open LostLoop to review your match.'
      : 'Found at ${preview['location']} · ${preview['title']}. Is it yours?';
  if (FirebaseAuth.instance.currentUser?.uid != uid) return;
  await alerts.show(
    alertId(id),
    matchHeading(preview),
    body,
    NotificationDetails(
      android: AndroidNotificationDetails(
        'lostloop_matches_v1',
        'Item matches',
        importance: Importance.high,
        priority: Priority.high,
        visibility: NotificationVisibility.private,
        color: const Color(0xff143df4),
        largeIcon: photo,
        styleInformation: BigTextStyleInformation(body),
        onlyAlertOnce: true,
        actions: const [
          AndroidNotificationAction('view', 'View match', showsUserInterface: true),
          AndroidNotificationAction('chat', 'Message finder', showsUserInterface: true),
        ],
      ),
    ),
    payload: jsonEncode({'matchId': id, 'recipientUid': uid}),
  );
}
