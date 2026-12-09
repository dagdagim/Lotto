import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';

/// Whether the phone lets Nati Lotto show notifications.
enum PushPermission { granted, denied, notDetermined, unsupported }

/// Where a tapped notification should take the member.
class PushTarget {
  const PushTarget({this.auctionId});

  factory PushTarget.fromData(Map<String, dynamic> data) {
    final auctionId = data['auctionId'];
    return PushTarget(
      auctionId: auctionId is String && auctionId.isNotEmpty ? auctionId : null,
    );
  }

  final String? auctionId;

  String get route =>
      auctionId != null ? '/auctions/$auctionId' : '/notifications';
}

/// Phone push notifications through Firebase Cloud Messaging.
///
/// * Android shows pushes itself while the app is in the background or closed,
///   on the high-importance [channelId] channel, so they pop up as heads-up
///   alerts. While the app is open, [onForegroundMessage] shows them through
///   flutter_local_notifications instead.
/// * The device token is registered with the API after sign-in ([attach]) and
///   removed on sign-out ([detach]).
///
/// Disabled (every method a no-op) on web, in demo mode, and when the build
/// has no Firebase config (android/app/google-services.json).
///
/// Uses FCM registration tokens (getToken / onTokenRefresh / deleteToken),
/// which firebase_messaging 17 marks deprecated in favour of Firebase
/// Installation ID "direct send". The API sends with the HTTP v1 `token`
/// field, which targets registration tokens; switch both sides together.
// ignore_for_file: deprecated_member_use
class PushService {
  PushService._({required this.isSupported, this.messaging, this.local});

  factory PushService.disabled() => PushService._(isSupported: false);

  static const channelId = 'nati_alerts';
  static const _channel = AndroidNotificationChannel(
    channelId,
    'Nati Lotto alerts',
    description: 'Results, closing reminders and announcements from Nati Lotto',
    importance: Importance.high,
  );

  final bool isSupported;
  final FirebaseMessaging? messaging;
  final FlutterLocalNotificationsPlugin? local;

  final _taps = StreamController<PushTarget>.broadcast();
  final _received = StreamController<void>.broadcast();
  PushTarget? _pendingTap;
  StreamSubscription<String>? _tokenRefresh;
  String? _registeredToken;

  /// Notification taps (app opened from a push, or a foreground alert tapped).
  Stream<PushTarget> get taps => _taps.stream;

  /// Fires when a push arrives while the app is open (refresh the inbox).
  Stream<void> get received => _received.stream;

  /// The tap that launched the app from a closed state, consumed once.
  PushTarget? takePendingTap() {
    final tap = _pendingTap;
    _pendingTap = null;
    return tap;
  }

  static Future<PushService> initialize(AppConfig config) async {
    final mobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (!mobile || config.useDemoData || !config.hasRemoteApi) {
      return PushService.disabled();
    }
    try {
      await Firebase.initializeApp();
    } catch (error) {
      // No google-services.json in this build: run without push.
      debugPrint('Push notifications disabled: $error');
      return PushService.disabled();
    }

    final local = FlutterLocalNotificationsPlugin();
    final service = PushService._(
      isSupported: true,
      messaging: FirebaseMessaging.instance,
      local: local,
    );
    await local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_nati'),
        // Permission is asked from our own prompt, not at start-up.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null || payload.isEmpty) return;
        service._emitTap(
          PushTarget.fromData(jsonDecode(payload) as Map<String, dynamic>),
        );
      },
    );
    await local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);

    FirebaseMessaging.onMessage.listen(service._showForeground);
    FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => service._emitTap(PushTarget.fromData(message.data)),
    );
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) {
      service._pendingTap = PushTarget.fromData(initial.data);
    }
    return service;
  }

  Future<PushPermission> permission() async {
    if (!isSupported) return PushPermission.unsupported;
    return _map(await messaging!.getNotificationSettings());
  }

  /// Shows the system permission dialog (Android 13+, iOS).
  Future<PushPermission> requestPermission() async {
    if (!isSupported) return PushPermission.unsupported;
    return _map(
      await messaging!.requestPermission(alert: true, badge: true, sound: true),
    );
  }

  /// Registers this phone with the API for the signed-in member. Safe to call
  /// repeatedly; does nothing until notifications are allowed.
  Future<void> attach(ApiClient api) async {
    if (!isSupported || await permission() != PushPermission.granted) return;
    try {
      final token = await messaging!.getToken();
      if (token != null) await _register(api, token);
      _tokenRefresh ??= messaging!.onTokenRefresh.listen(
        (token) => _register(api, token),
      );
    } catch (error) {
      debugPrint('Push registration failed: $error');
    }
  }

  /// Stops pushes to this phone. Call before the session token is cleared.
  Future<void> detach(ApiClient api) async {
    if (!isSupported) return;
    await _tokenRefresh?.cancel();
    _tokenRefresh = null;
    final token = _registeredToken;
    _registeredToken = null;
    try {
      if (token != null) {
        await api.delete<dynamic>('/devices/fcm-token', data: {'token': token});
      }
      await messaging!.deleteToken();
    } catch (error) {
      debugPrint('Push unregistration failed: $error');
    }
  }

  Future<void> _register(ApiClient api, String token) async {
    await api.post<dynamic>(
      '/devices/fcm-token',
      data: {
        'token': token,
        'platform': defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      },
    );
    _registeredToken = token;
  }

  Future<void> _showForeground(RemoteMessage message) async {
    _received.add(null);
    final notification = message.notification;
    if (notification == null) return;
    await local!.show(
      id: message.messageId.hashCode,
      title: notification.title,
      body: notification.body,
      payload: jsonEncode(message.data),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_nati',
          color: const Color(0xFFC8462A),
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }

  void _emitTap(PushTarget target) {
    if (_taps.hasListener) {
      _taps.add(target);
    } else {
      _pendingTap = target;
    }
  }

  static PushPermission _map(NotificationSettings settings) {
    return switch (settings.authorizationStatus) {
      AuthorizationStatus.authorized ||
      AuthorizationStatus.provisional => PushPermission.granted,
      AuthorizationStatus.denied ||
      AuthorizationStatus.deniedPermanently => PushPermission.denied,
      AuthorizationStatus.notDetermined => PushPermission.notDetermined,
    };
  }
}
