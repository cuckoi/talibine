import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/utils/format.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:logger/web.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Polls the server for new listings while a user is logged in and shows
/// them as system notifications plus an in-app list (bell in Home).
///
/// Polling only runs while the app process is alive; delivery to a closed
/// app needs a push service (FCM/APNs).
class NotificationService extends ChangeNotifier {
  static const _interval = Duration(seconds: 30);
  static const _prefsKey = 'notifications_last_id';
  var logger = Logger(printer: PrettyPrinter());
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _pluginReady = false;
  Timer? _timer;
  String? _username;
  int? _lastId;
  bool _polling = false;

  /// Received this session, newest first.
  final List<Map<String, dynamic>> items = [];
  int unread = 0;

  /// Called by the provider whenever the logged-in user changes.
  void setUser(String? username) {
    if (username == _username) return;
    _username = username;
    _timer?.cancel();
    _timer = null;
    items.clear();
    unread = 0;
    if (username != null) {
      _start();
    } else {
      // called from the provider update (during build): notify afterwards
      Future.microtask(notifyListeners);
    }
  }

  Future<void> _start() async {
    await _initPlugin();
    final prefs = await SharedPreferences.getInstance();
    _lastId = prefs.getInt(_prefsKey);
    logger.d('notifications: start with lastId=$_lastId');
    await _poll();
    _timer = Timer.periodic(_interval, (_) => _poll());
  }

  void markAllRead() {
    if (unread == 0) return;
    unread = 0;
    notifyListeners();
  }

  Future<void> _initPlugin() async {
    if (_pluginReady || kIsWeb) return;
    try {
      const darwin = DarwinInitializationSettings();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: darwin,
          macOS: darwin,
          linux: LinuxInitializationSettings(defaultActionName: 'Aç'),
        ),
      );
      // Android 13+ needs the runtime permission
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _pluginReady = true;
    } catch (e) {
      debugPrint('notifications unavailable: $e');
    }
  }

  Future<void> _poll() async {
    final username = _username;
    if (username == null || _polling) return;
    _polling = true;
    try {
      final query = {'username': username, 'since': ?_lastId?.toString()};
      logger.d('notifications: poll $query');
      final res = await http.get(Uri.parse(Constants.notifications).replace(queryParameters: query));
      logger.d('notifications: ${res.statusCode} ${res.body}');
      if (res.statusCode != 200 || username != _username) return;
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final fresh = ((body['notifications'] as List?) ?? []).cast<Map<String, dynamic>>();
      final firstRun = _lastId == null;
      final lastId = (body['last_id'] as num?)?.toInt();
      final newest = fresh.isEmpty ? null : (fresh.last['id'] as num).toInt();
      final ids = [?lastId, ?newest, ?_lastId];
      final next = (lastId != null && _lastId != null && lastId < _lastId!)
        ? lastId
        : (ids.isEmpty ? null : ids.reduce(math.max));
      if (next != null && next != _lastId) {
        _lastId = next;
        (await SharedPreferences.getInstance()).setInt(_prefsKey, next);
      }
      if (firstRun || fresh.isEmpty) return;
      items.insertAll(0, fresh.reversed);
      unread += fresh.length;
      notifyListeners();
      for (final n in fresh) {
        await _show(n);
      }
    } catch (e) {
      debugPrint('notification poll failed: $e');
    } finally {
      _polling = false;
    }
  }

  Future<void> _show(Map<String, dynamic> n) async {
    if (!_pluginReady) return;
    await _plugin.show(
      id: (n['id'] as num).toInt(),
      title: '${n['title'] ?? 'Yeni ilan'}',
      body: '${n['body'] ?? ''}',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'new_listings',
          'Yeni ilanlar',
          channelDescription: 'Yeni eklenen ilanlar',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
      ),
    );
  }

  /// "`user` tarafından ... tarihinde eklendi" for a notification row.
  static String stamp(Map<String, dynamic> n) => addedStamp(n['published_by'], n['inserted_at']);

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
