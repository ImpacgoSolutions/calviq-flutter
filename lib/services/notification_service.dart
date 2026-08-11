import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  static Future<void> init() async {
    if (_initialized) return;

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );

    _initialized = true;
  }

  static Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    await init();
    const androidDetails = AndroidNotificationDetails(
      'dfms_channel',
      'DairyPro Alerts',
      channelDescription: 'Farm management alerts and reminders',
      importance: Importance.high,
      priority: Priority.high,
    );
    const iosDetails = DarwinNotificationDetails();
    await _plugin.show(
      id,
      title,
      body,
      const NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: payload,
    );
  }

  static Future<void> showWithdrawalAlert(String cowTag, int daysLeft) async {
    await show(
      id: cowTag.hashCode,
      title: 'Withdrawal Period Alert',
      body: daysLeft <= 0
          ? '$cowTag: Withdrawal period has ended — milk safe to sell.'
          : '$cowTag: $daysLeft day${daysLeft == 1 ? "" : "s"} remaining in withdrawal period.',
    );
  }

  static Future<void> showTaskReminder(String taskTitle, String dueDate) async {
    await show(
      id: taskTitle.hashCode,
      title: 'Task Reminder',
      body: '$taskTitle is due on $dueDate.',
    );
  }

  static Future<void> showOverdueTask(String taskTitle) async {
    await show(
      id: 'overdue_${taskTitle}'.hashCode,
      title: 'Overdue Task',
      body: '$taskTitle is overdue and needs attention.',
    );
  }

  static Future<void> showCalvingAlert(String cowTag, int daysUntil) async {
    await show(
      id: 'calving_$cowTag'.hashCode,
      title: 'Calving Alert',
      body: daysUntil <= 0
          ? '$cowTag is overdue for calving — check immediately.'
          : '$cowTag expected to calve in $daysUntil day${daysUntil == 1 ? "" : "s"}.',
    );
  }

  static Future<void> showServiceDueAlert(String equipmentName) async {
    await show(
      id: 'service_$equipmentName'.hashCode,
      title: 'Service Due',
      body: '$equipmentName is due for maintenance.',
    );
  }

  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  static Future<void> cancel(int id) async {
    await _plugin.cancel(id);
  }
}
