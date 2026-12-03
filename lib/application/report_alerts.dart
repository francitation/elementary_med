import 'package:flutter/services.dart';

const reportAlertsChannel = MethodChannel('elementary/report_alerts');

Future<bool> reportAlertFlag(String method, [bool? value]) async {
  try {
    return await reportAlertsChannel.invokeMethod<bool>(method, value) ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

Future<void> showLearningReportAlert(String id) async {
  try {
    await reportAlertsChannel.invokeMethod<void>('show', id);
  } on PlatformException {
    // Alerts are optional; the report is already stored.
  } on MissingPluginException {
    // Local report alerts are implemented on Android.
  }
}
