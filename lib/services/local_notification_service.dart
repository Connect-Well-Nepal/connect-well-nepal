import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;
// ignore: unused_import
import 'package:timezone/data/latest_all.dart'; // Required for timezone data

/// LocalNotificationService - Handles local notifications for appointment reminders
///
/// Features:
/// - Schedule appointment reminders
/// - Cancel scheduled notifications
/// - Handle notification permissions
class LocalNotificationService {
  static final LocalNotificationService _instance =
      LocalNotificationService._internal();
  factory LocalNotificationService() => _instance;
  LocalNotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  /// Initialize the notification service
  Future<bool> initialize() async {
    if (_isInitialized) return true;

    try {
      // Initialize timezone database
      // The data file import automatically initializes timezones
      // Set local timezone to Kathmandu
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Kathmandu'));
      } catch (e) {
        // If location not found, use UTC
        debugPrint('Could not set timezone to Asia/Kathmandu: $e');
      }

      // Android initialization settings
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );

      // iOS initialization settings
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      // Initialization settings
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      // Initialize plugin
      final initialized = await _notifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      if (initialized ?? false) {
        _isInitialized = true;
        debugPrint('Local notifications initialized successfully');
      }

      return initialized ?? false;
    } catch (e) {
      debugPrint('Error initializing local notifications: $e');
      return false;
    }
  }

  /// Handle notification tap
  void _onNotificationTapped(NotificationResponse response) {
    debugPrint('Notification tapped: ${response.id}');
    debugPrint('Payload: ${response.payload}');
  }

  /// Request notification permissions (iOS)
  Future<bool> requestPermissions() async {
    try {
      if (!_isInitialized) {
        await initialize();
      }

      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      if (androidPlugin != null) {
        final granted = await androidPlugin.requestNotificationsPermission();
        return granted ?? false;
      }

      return true;
    } catch (e) {
      debugPrint('Error requesting permissions: $e');
      return false;
    }
  }

  /// Schedule appointment reminder notification
  ///
  /// [appointmentId] - Unique ID for the appointment

  /// [appointmentDateTime] - Date and time of the appointment
  /// [reminderMinutes] - Minutes before appointment to show reminder (default: 30)
  Future<bool> scheduleAppointmentReminder({
    required String appointmentId,

    required DateTime appointmentDateTime,
    int reminderMinutes = 30,
  }) async {
    try {
      if (!_isInitialized) {
        await initialize();
      }

      // Calculate reminder time
      final reminderTime = appointmentDateTime.subtract(
        Duration(minutes: reminderMinutes),
      );

      // Don't schedule if reminder time is in the past
      if (reminderTime.isBefore(DateTime.now())) {
        debugPrint('Reminder time is in the past, skipping notification');
        return false;
      }

      // Convert to timezone-aware datetime
      final scheduledDate = tz.TZDateTime.from(reminderTime, tz.local);

      // Notification details
      const androidDetails = AndroidNotificationDetails(
        'appointments',
        'Appointment Reminders',
        channelDescription: 'Notifications for upcoming appointments',
        importance: Importance.high,
        priority: Priority.high,
        showWhen: true,
        enableVibration: true,
        playSound: true,
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      // Schedule notification
      await _notifications.zonedSchedule(
        _id(appointmentId),
        'Appointment Reminder',
        'A visit is coming up. Open Connect Well Nepal for details.',
        scheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: appointmentId,
      );

      debugPrint(
        'Appointment reminder scheduled: $appointmentId at $scheduledDate',
      );
      return true;
    } catch (e) {
      debugPrint('Error scheduling appointment reminder: $e');
      return false;
    }
  }

  // A stable 31-bit ID across device restarts.
  int _id(String value) =>
      value.codeUnits.fold<int>(0, (n, c) => (31 * n + c) & 0x7fffffff);

  Future<void> cancelAllReminders() async {
    if (!kIsWeb && _isInitialized) await _notifications.cancelAll();
  }

  Future<void> cancel(String id) => _notifications.cancel(_id(id));
}
