import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:home_widget/home_widget.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/notification_model.dart';

/// Platform abstraction for local OS notifications so unit/widget tests can
/// verify scheduling and instant alerts without platform channels.
abstract class LocalNotificationClient {
  Future<bool> initialize({
    required ValueChanged<String?> onSelectPayload,
  });

  Future<NotificationPermissionStatus> checkPermissions();

  Future<bool> requestPermission();

  Future<bool> requestExactAlarmPermission();

  Future<bool> openSystemNotificationSettings();

  Future<String?> getLaunchPayload();

  Future<bool> showInstant({
    required int id,
    required String title,
    required String body,
    required RupopiNotificationCategory category,
    RupopiNotificationAction action = RupopiNotificationAction.none,
  });

  Future<void> syncScheduled(List<ScheduledNotificationPlan> plans);

  Future<void> cancelAll();
}

/// Real cross-platform Android & iOS local notification client powered by
/// `flutter_local_notifications`.
class FlutterLocalNotificationService implements LocalNotificationClient {
  FlutterLocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const Color _androidAccentInk = Color(0xFF29222E);

  /// Daftar ajakan mencatat yang sudah terjadwal. Widget membatalkan yang tidak
  /// perlu lagi begitu ada yang dicatat dari sana, lihat `RupopiReminders` di
  /// `RupopiQuickLogQueue.kt`.
  static const _widgetReminderKey = 'rupopi_log_reminders';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _tzInitialized = false;
  tz.Location _localLocation = tz.UTC;

  bool get _isMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin =>
      Platform.isAndroid
      ? _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
      : null;

  IOSFlutterLocalNotificationsPlugin? get _iosPlugin => Platform.isIOS
      ? _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
      : null;

  void _ensureTimezoneReady() {
    if (_tzInitialized) return;
    tz_data.initializeTimeZones();
    final nowOffset = DateTime.now().timeZoneOffset;

    // Prioritize Indonesian timezones when offset matches (+7/+8/+9), then scan all.
    const preferred = <String>[
      'Asia/Jakarta',
      'Asia/Makassar',
      'Asia/Jayapura',
      'Asia/Singapore',
      'UTC',
    ];
    tz.Location? matched;
    for (final name in preferred) {
      final loc = tz.timeZoneDatabase.locations[name];
      if (loc != null && loc.currentTimeZone.offset == nowOffset) {
        matched = loc;
        break;
      }
    }
    if (matched == null) {
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.currentTimeZone.offset == nowOffset) {
          matched = loc;
          break;
        }
      }
    }
    _localLocation = matched ?? tz.UTC;
    tz.setLocalLocation(_localLocation);
    _tzInitialized = true;
  }

  NotificationDetails _buildDetails(
    RupopiNotificationCategory category, {
    String? title,
    String? body,
  }) {
    final trimmedBody = body?.trim() ?? '';
    return NotificationDetails(
      android: AndroidNotificationDetails(
        category.channelId,
        category.channelName,
        channelDescription: category.channelDescription,
        importance: _importanceOf(category),
        priority: category.isQuiet ? Priority.defaultPriority : Priority.high,
        playSound: true,
        enableVibration: true,
        channelShowBadge: true,
        visibility: NotificationVisibility.public,
        category: AndroidNotificationCategory.reminder,
        color: _androidAccentInk,
        ticker: title ?? category.channelName,
        actions: [
          if (category.invitesLogging)
            AndroidNotificationAction(
              RupopiNotificationAction.openVoice.payload,
              'Catat suara',
              showsUserInterface: true,
            ),
        ],
        styleInformation: trimmedBody.isNotEmpty
            ? BigTextStyleInformation(
                trimmedBody,
                contentTitle: title,
              )
            : null,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: true,
        presentBadge: true,
      ),
    );
  }

  static Importance _importanceOf(RupopiNotificationCategory category) =>
      category.isQuiet ? Importance.defaultImportance : Importance.high;

  /// Tombol yang disentuh, atau isi notifikasinya kalau yang disentuh bukan
  /// tombol.
  static String? _payloadOf(NotificationResponse? response) {
    final button = response?.actionId ?? '';
    return button.isEmpty ? response?.payload : button;
  }

  Future<void> _ensureAndroidChannels() async {
    final android = _androidPlugin;
    if (android == null) return;

    for (final category in RupopiNotificationCategory.values) {
      try {
        await android.deleteNotificationChannel(
          channelId: category.legacyChannelId,
        );
      } catch (_) {}
      try {
        await android.createNotificationChannel(
          AndroidNotificationChannel(
            category.channelId,
            category.channelName,
            description: category.channelDescription,
            importance: _importanceOf(category),
            playSound: true,
            enableVibration: true,
            showBadge: true,
          ),
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[RupopiNotif] createChannel ${category.channelId} failed: $e');
        }
      }
    }
  }

  @override
  Future<bool> initialize({
    required ValueChanged<String?> onSelectPayload,
  }) async {
    if (_initialized) return true;
    if (!_isMobilePlatform) return false;
    try {
      _ensureTimezoneReady();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_rupopi'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          defaultPresentAlert: true,
          defaultPresentBanner: true,
          defaultPresentList: true,
          defaultPresentSound: true,
          defaultPresentBadge: true,
        ),
      );
      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          onSelectPayload(_payloadOf(response));
        },
      );
      await _ensureAndroidChannels();
      _initialized = true;
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('[RupopiNotif] initialize failed: $e');
      return false;
    }
  }

  @override
  Future<NotificationPermissionStatus> checkPermissions() async {
    if (!_isMobilePlatform) return const NotificationPermissionStatus();
    try {
      if (Platform.isAndroid) {
        final android = _androidPlugin;
        final notifEnabled = await android?.areNotificationsEnabled() ?? true;
        final exactEnabled =
            await android?.canScheduleExactNotifications() ?? true;
        return NotificationPermissionStatus(
          notificationsEnabled: notifEnabled,
          exactAlarmsEnabled: exactEnabled,
        );
      }
      if (Platform.isIOS) {
        final status = await _iosPlugin?.checkPermissions();
        return NotificationPermissionStatus(
          notificationsEnabled: status?.isEnabled ?? false,
          exactAlarmsEnabled: true,
        );
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[RupopiNotif] checkPermissions failed: $e');
    }
    return const NotificationPermissionStatus();
  }

  @override
  Future<bool> requestPermission() async {
    if (!_isMobilePlatform) return false;
    try {
      if (Platform.isIOS) {
        final granted = await _iosPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      if (Platform.isAndroid) {
        final android = _androidPlugin;
        final granted = await android?.requestNotificationsPermission();
        final enabled = await android?.areNotificationsEnabled();
        return enabled ?? granted ?? true;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[RupopiNotif] requestPermission failed: $e');
      return false;
    }
    return false;
  }

  @override
  Future<bool> requestExactAlarmPermission() async {
    if (!_isMobilePlatform) return true;
    if (!Platform.isAndroid) return true;
    try {
      final android = _androidPlugin;
      final alreadyGranted =
          await android?.canScheduleExactNotifications() ?? false;
      if (alreadyGranted) return true;
      await android?.requestExactAlarmsPermission();
      return await android?.canScheduleExactNotifications() ?? false;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[RupopiNotif] requestExactAlarmPermission failed: $e');
      }
      return false;
    }
  }

  @override
  Future<bool> openSystemNotificationSettings() async {
    if (!_isMobilePlatform) return false;
    try {
      if (Platform.isAndroid) {
        return await _androidPlugin?.openAppNotificationSettings() ?? false;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[RupopiNotif] openSystemNotificationSettings failed: $e');
      }
    }
    return false;
  }

  @override
  Future<String?> getLaunchPayload() async {
    if (!_isMobilePlatform) return null;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp == true) {
        return _payloadOf(details?.notificationResponse);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[RupopiNotif] getLaunchPayload failed: $e');
    }
    return null;
  }

  @override
  Future<bool> showInstant({
    required int id,
    required String title,
    required String body,
    required RupopiNotificationCategory category,
    RupopiNotificationAction action = RupopiNotificationAction.none,
  }) async {
    if (!_isMobilePlatform) return false;
    if (!_initialized) {
      final ok = await initialize(onSelectPayload: (_) {});
      if (!ok) return false;
    }
    try {
      if (Platform.isAndroid) {
        final enabled = await _androidPlugin?.areNotificationsEnabled() ?? true;
        if (!enabled) return false;
      }
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: _buildDetails(
          category,
          title: title,
          body: body,
        ),
        payload: action.payload,
      );
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('[RupopiNotif] showInstant failed: $e');
      return false;
    }
  }

  @override
  Future<void> syncScheduled(List<ScheduledNotificationPlan> plans) async {
    if (!_isMobilePlatform) return;
    if (!_initialized) {
      final ok = await initialize(onSelectPayload: (_) {});
      if (!ok) return;
    }
    try {
      _ensureTimezoneReady();
      // Cancel ONLY pending scheduled alarms so currently displayed instant
      // notifications (budget alerts, test notifications) remain visible.
      await _plugin.cancelAllPendingNotifications();

      var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
      if (Platform.isAndroid) {
        final canExact =
            await _androidPlugin?.canScheduleExactNotifications() ?? false;
        if (canExact) {
          scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
        }
      }

      final now = tz.TZDateTime.now(_localLocation);
      for (final plan in plans) {
        final target = tz.TZDateTime(
          _localLocation,
          plan.scheduledAt.year,
          plan.scheduledAt.month,
          plan.scheduledAt.day,
          plan.scheduledAt.hour,
          plan.scheduledAt.minute,
          plan.scheduledAt.second,
        );
        if (!target.isAfter(now)) continue;

        final matchComponents = plan.repeatDaily
            ? DateTimeComponents.time
            : plan.repeatWeekly
                ? DateTimeComponents.dayOfWeekAndTime
                : null;

        final details = _buildDetails(
          plan.category,
          title: plan.title,
          body: plan.body,
        );

        try {
          await _plugin.zonedSchedule(
            id: plan.id,
            title: plan.title,
            body: plan.body,
            scheduledDate: target,
            notificationDetails: details,
            androidScheduleMode: scheduleMode,
            payload: plan.action.payload,
            matchDateTimeComponents: matchComponents,
          );
        } on PlatformException catch (e) {
          if (e.code == 'exact_alarms_not_permitted' &&
              scheduleMode != AndroidScheduleMode.inexactAllowWhileIdle) {
            scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
            await _plugin.zonedSchedule(
              id: plan.id,
              title: plan.title,
              body: plan.body,
              scheduledDate: target,
              notificationDetails: details,
              androidScheduleMode: scheduleMode,
              payload: plan.action.payload,
              matchDateTimeComponents: matchComponents,
            );
          } else {
            if (kDebugMode) {
              debugPrint('[RupopiNotif] zonedSchedule ${plan.id} failed: $e');
            }
          }
        }
      }
      await _shareWithWidget(plans);
    } catch (e) {
      if (kDebugMode) debugPrint('[RupopiNotif] syncScheduled failed: $e');
    }
  }

  Future<void> _shareWithWidget(List<ScheduledNotificationPlan> plans) async {
    if (!Platform.isAndroid) return;
    await HomeWidget.saveWidgetData<String>(
      _widgetReminderKey,
      jsonEncode([
        for (final plan in plans)
          if (plan.unneededSince case final since?)
            {
              'id': plan.id,
              'since': since.millisecondsSinceEpoch,
              'at': plan.scheduledAt.millisecondsSinceEpoch,
            },
      ]),
    );
  }

  @override
  Future<void> cancelAll() async {
    if (!_isMobilePlatform) return;
    try {
      await _plugin.cancelAll();
      await _shareWithWidget(const []);
    } catch (e) {
      if (kDebugMode) debugPrint('[RupopiNotif] cancelAll failed: $e');
    }
  }
}
