import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

// NotificationService manages local due-date reminders safely across mobile & web
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  // Initializes timezone data and platform notification settings
  Future<void> initNotifications() async {
    if (_isInitialized || kIsWeb) return;

    tz.initializeTimeZones();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notificationsPlugin.initialize(settings: initSettings);
    _isInitialized = true;
  }

  // Triggers an immediate reminder notification on Android/iOS
  Future<void> showInstantReminder({
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    await initNotifications();

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'smartinterestx_due_channel',
      'Loan Due Reminders',
      channelDescription: 'Alerts before loan repayment due dates',
      importance: Importance.max,
      priority: Priority.high,
    );

    const NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );

    await _notificationsPlugin.show(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

  // Schedules a reminder X days before the loan's due date
  Future<void> scheduleDueDateReminder({
    required String loanId,
    required String contactName,
    required double amount,
    required String dueDateStr,
    required int daysBefore,
  }) async {
    if (kIsWeb || dueDateStr.isEmpty) return;
    await initNotifications();

    DateTime? due = DateTime.tryParse(dueDateStr);
    if (due == null) return;

    DateTime reminderTime = DateTime(
      due.year,
      due.month,
      due.day,
      9,
      0,
    ).subtract(Duration(days: daysBefore));

    if (reminderTime.isBefore(DateTime.now())) return;

    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'smartinterestx_due_channel',
      'Loan Due Reminders',
      channelDescription: 'Alerts before loan repayment due dates',
      importance: Importance.high,
      priority: Priority.high,
    );

    await _notificationsPlugin.zonedSchedule(
      id: loanId.hashCode,
      title: 'Upcoming Loan Due Date',
      body:
          '$contactName • ₹${amount.toStringAsFixed(0)} due in $daysBefore day(s) ($dueDateStr)',
      scheduledDate: tz.TZDateTime.from(reminderTime, tz.local),
      notificationDetails: const NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }
}