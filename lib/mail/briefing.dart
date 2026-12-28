import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

import '../screens/settings.dart';
import 'mail_inbox.dart';

/// 아침 브리핑 is on, [now] is past its time, and it hasn't gone out today.
bool briefingDue(AppSettings s, String? briefedOn, DateTime now) =>
    s.briefing &&
    now.hour * 60 + now.minute >= s.briefingMinutes &&
    briefedOn != AppSettings.dayKey(now);

/// The notification text, or null when there is nothing to tell.
String? briefingText(int unread, int important) {
  if (unread <= 0) return null;
  final imp = important > 0 ? ', 중요한 것 $important통' : '';
  return '안 읽은 메일 $unread통$imp · 눌러서 들어 보세요';
}

/// Also the iOS BGTaskScheduler identifier: it is in Info.plist and
/// AppDelegate.swift too.
const briefingTask = 'com.applegend.alphamail.briefing';

final _notes = FlutterLocalNotificationsPlugin();

/// Set when the user opens the app from the briefing notification; home
/// starts the same reading as its 읽어 줘 and clears it.
final briefingTapped = ValueNotifier<bool>(false);

/// Safe to call again; the background isolate calls it too.
Future<void> initNotifications() async {
  await _notes.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      // Asked when the switch is turned on, not at launch.
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
      ),
    ),
    onDidReceiveNotificationResponse: (_) => briefingTapped.value = true,
  );
  // The app was closed and the notification started it.
  final launch = await _notes.getNotificationAppLaunchDetails();
  if (launch?.didNotificationLaunchApp ?? false) briefingTapped.value = true;
}

/// Asks the system for the right to show notifications; false when refused.
Future<bool> askNotificationPermission() async {
  final android = _notes
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  final ios = _notes
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();
  if (android != null) {
    return await android.requestNotificationsPermission() ?? false;
  }
  return await ios?.requestPermissions(alert: true, sound: true) ?? false;
}

Future<void> _show(String text) => _notes.show(
  id: 1,
  title: 'Alpha Mail',
  body: text,
  notificationDetails: const NotificationDetails(
    android: AndroidNotificationDetails(
      'briefing',
      '아침 브리핑',
      importance: Importance.defaultImportance,
    ),
    iOS: DarwinNotificationDetails(),
  ),
);

/// Hourly check while on; the check itself decides if today's is due.
Future<void> scheduleBriefing(bool on) async {
  final work = Workmanager();
  if (!on) return work.cancelByUniqueName(briefingTask);
  await work.registerPeriodicTask(
    briefingTask,
    briefingTask,
    frequency: const Duration(hours: 1),
    // Keeps the next run's time when the app starts and calls this again.
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    constraints: Constraints(networkType: NetworkType.connected),
  );
}

/// The unread count and important count the briefing tells.
Future<({int unread, int important})> countUnread() async {
  // The model never answers here: a background run must not wake Gemma.
  final inbox = MailInbox(judge: (_) async => null);
  try {
    await inbox.load();
    final n = inbox.accounts.length;
    // Every account failing is not "no mail"; try again next hour.
    if (n > 0 && inbox.errors.length == n) throw StateError(inbox.error!);
    return (
      unread: n == 0 ? 0 : inbox.toReadCount,
      important: n == 0 ? 0 : inbox.recentImportant,
    );
  } finally {
    inbox.dispose();
  }
}

/// The day the briefing last went out ([AppSettings.dayKey]). Its own file,
/// written only by the background job: settings.json is written by the app,
/// and two writers of one file lose each other's changes.
Future<File> get _briefedFile async =>
    File('${(await getApplicationSupportDirectory()).path}/briefed_on');

Future<String?> readBriefedOn() async {
  try {
    return (await (await _briefedFile).readAsString()).trim();
  } catch (_) {
    return null;
  }
}

Future<void> writeBriefedOn(String day) async =>
    (await _briefedFile).writeAsString(day);

/// One background run. Returns true when done (told, or nothing to tell);
/// an error is logged and leaves the mark alone so the next hour retries.
Future<bool> runBriefing({
  DateTime? now,
  Future<AppSettings> Function() load = AppSettings.load,
  Future<({int unread, int important})> Function() count = countUnread,
  Future<void> Function(String text) notify = _show,
  Future<String?> Function() readMark = readBriefedOn,
  Future<void> Function(String day) writeMark = writeBriefedOn,
}) async {
  try {
    final settings = await load();
    final at = now ?? DateTime.now();
    if (!briefingDue(settings, await readMark(), at)) return true;
    final (:unread, :important) = await count();
    final text = briefingText(unread, important);
    if (text != null) await notify(text);
    await writeMark(AppSettings.dayKey(at));
  } catch (e) {
    debugPrint('Briefing not sent: $e');
  }
  return true;
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    await initNotifications();
    return runBriefing();
  });
}
