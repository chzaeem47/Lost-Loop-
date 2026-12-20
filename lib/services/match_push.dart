import 'dart:async';
import 'dart:convert';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../features/listings/listing_service.dart';
import '../features/listings/listing_details/listing_details_screen.dart';

class MatchPush {
  static final navigator = GlobalKey<NavigatorState>();
  static bool _started = false;
  static bool _authReady = false;
  static bool _opening = false;
  static RemoteMessage? _pending;
  static final messenger = GlobalKey<ScaffoldMessengerState>();
  static const enabled = bool.fromEnvironment('LOSTLOOP_MATCH_PUSH');
  static const origin = String.fromEnvironment('LOSTLOOP_API_ORIGIN',
      defaultValue: 'https://lost-loop-backend.vercel.app');
  static bool get supported => enabled && !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;
  static String? _uid;
  static String? _last;
  static Future<void> _queue = Future.value();

  static void start() {
    if (!supported || _started) return;
    _started = true;
    FirebaseAuth.instance.authStateChanges().listen((user) {
      _uid = user?.uid;
      _last = null;
      final firstAuth = !_authReady;
      _authReady = true;
      if (user != null) {
        _schedule(user);
        final pending = _pending;
        _pending = null;
        if (pending != null) {
          if (firstAuth) {
            unawaited(_open(pending));
          } else {
            // A sign-in may still be replacing routes. Offer an explicit tap.
            WidgetsBinding.instance.addPostFrameCallback((_) => _offer(pending));
          }
        }
      }
    });
    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && _uid == user.uid) _schedule(user);
    }, onError: (Object _) => debugPrint('Match token refresh failed'));

    FirebaseMessaging.onMessage.listen(_offer);
    FirebaseMessaging.onMessageOpenedApp.listen(_receivedTap);
    unawaited(_initialMessage());
  }

  static bool _valid(RemoteMessage message) {
    final id = message.data['matchId'];
    return message.data['kind'] == 'listing_match' &&
        id is String && RegExp(r'^[a-f0-9]{64}$').hasMatch(id);
  }

  static Future<void> _initialMessage() async {
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      if (message != null) _receivedTap(message);
    } catch (_) {
      debugPrint('Could not read the startup notification');
    }
  }

  static void _receivedTap(RemoteMessage message) {
    if (!_valid(message)) return;
    if (!_authReady || _uid == null) {
      _pending = message;
      return;
    }
    unawaited(_open(message));
  }

  static void _offer(RemoteMessage message) {
    if (!_valid(message) || _uid == null) return;
    messenger.currentState?.showSnackBar(
      SnackBar(
        content: const Text('A possible match was found for your lost item.'),
        action: SnackBarAction(label: 'View', onPressed: () {
          unawaited(_open(message));
        }),
      ),
    );
  }

  static void _notice(String text) {
    messenger.currentState?.showSnackBar(SnackBar(content: Text(text)));
  }

  static Future<void> _open(RemoteMessage message) async {
    if (!_valid(message) || _opening) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _uid != user.uid) return;
    _opening = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      final uri = Uri.parse(origin).resolve('/api/match-open');
      if (uri.scheme != 'https') throw StateError('HTTPS required');
      final idToken = await user.getIdToken();
      final check = await FirebaseAppCheck.instance.getToken();
      if (idToken == null || check == null || _uid != user.uid ||
          FirebaseAuth.instance.currentUser?.uid != user.uid) return;

      final response = await http.post(uri, headers: {
        'Authorization': 'Bearer $idToken',
        'X-Firebase-AppCheck': check,
        'Content-Type': 'application/json',
      }, body: jsonEncode({'matchId': message.data['matchId']}))
          .timeout(const Duration(seconds: 10));

      if (_uid != user.uid || FirebaseAuth.instance.currentUser?.uid != user.uid) return;
      if (response.statusCode == 404) {
        _notice('This match is no longer available.');
        return;
      }
      if (response.statusCode != 200) throw StateError('Match request failed');
      final data = jsonDecode(response.body);
      final listingId = data['listingId'];
      if (listingId is! String || listingId.isEmpty || listingId.contains('/')) {
        throw StateError('Invalid match response');
      }

      final listing = await ListingService().getListingById(listingId)
          .timeout(const Duration(seconds: 10));
      if (_uid != user.uid || FirebaseAuth.instance.currentUser?.uid != user.uid) return;
      if (listing == null || listing.status != 'active' || listing.type != 'found') {
        _notice('This match is no longer available.');
        return;
      }

      final nav = navigator.currentState;
      if (nav == null || !nav.mounted) return;
      await nav.push(MaterialPageRoute<void>(
        builder: (_) => ListingDetails(listing: listing),
      ));
    } catch (_) {
      if (_uid == user.uid) _notice('Could not open the match. Check your connection.');
    } finally {
      _opening = false;
    }
  }

  static void _schedule(User user) {
    _queue = _queue.then((_) async {
      try {
        if (_uid != user.uid) return;
        final fcm = FirebaseMessaging.instance;
        final permission = await fcm.requestPermission();
        if (permission.authorizationStatus != AuthorizationStatus.authorized) return;
        final token = await fcm.getToken();
        if (_uid != user.uid || token == null || token == _last) return;
        await _post(user, token, 'register');
        if (_uid == user.uid) _last = token;
        if (kDebugMode) debugPrint('LostLoop match device registered');
      } catch (_) {
        debugPrint('Match registration failed. Check backend and App Check.');
      }
    });
  }

  static Future<void> _post(User user, String token, String action) async {
    final uri = Uri.parse(origin).resolve('/api/match-device');
    if (uri.scheme != 'https') throw StateError('HTTPS required');
    final id = await user.getIdToken();
    final check = await FirebaseAppCheck.instance.getToken();
    if (id == null || check == null || FirebaseAuth.instance.currentUser?.uid != user.uid ||
        (action == 'register' && _uid != user.uid)) throw StateError('Session changed');
    final response = await http.post(uri, headers: {
      'Authorization': 'Bearer $id',
      'X-Firebase-AppCheck': check,
      'Content-Type': 'application/json',
    }, body: jsonEncode({'token': token, 'action': action}))
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 204) throw StateError('Device request failed');
  }

  static Future<void> unregister() async {
    if (!supported) return;
    _uid = null;
    _pending = null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await _queue.timeout(const Duration(seconds: 3));
      final token = _last ?? await FirebaseMessaging.instance.getToken()
          .timeout(const Duration(seconds: 3));
      if (token != null) {
        await _post(user, token, 'remove').timeout(const Duration(seconds: 5));
      }
    } catch (_) {
      debugPrint('Match device removal failed');
    } finally {
      _last = null;
      try {
        await FirebaseMessaging.instance.deleteToken().timeout(const Duration(seconds: 4));
      } catch (_) {
        debugPrint('Match token deletion failed');
      }
    }
  }
}
