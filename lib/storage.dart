import 'package:flutter/services.dart';

/// Not enough room on the phone for a model download.
class NoSpace implements Exception {
  const NoSpace(this.message);
  final String message;
  @override
  String toString() => message;
}

const _channel = MethodChannel('alphamail/storage');

/// Free bytes on the app's volume, from MainActivity.kt and AppDelegate.swift;
/// null when the platform can't tell.
Future<int?> freeBytes() async {
  try {
    return await _channel.invokeMethod<int>('freeBytes');
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

/// The message to show when [need] bytes plus 500 MB to spare don't fit in
/// [free], or null. An unknown [free] never blocks.
String? spaceProblem(int? free, int need) {
  if (free == null || need <= 0) return null;
  final short = need + 500000000 - free;
  if (short <= 0) return null;
  final tenths = (short + 99999999) ~/ 100000000; // round up to 0.1 GB
  return '저장 공간이 ${tenths ~/ 10}.${tenths % 10}GB 더 필요해요. (M-01)';
}

/// Throws [NoSpace] if [need] bytes won't fit.
Future<void> requireSpace(int need) async {
  final message = spaceProblem(await freeBytes(), need);
  if (message != null) throw NoSpace(message);
}
