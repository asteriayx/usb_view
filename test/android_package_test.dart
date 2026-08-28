import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android launcher activity package matches application namespace', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    final activity = File(
      'android/app/src/main/kotlin/com/usbview/vl822monitor/MainActivity.kt',
    ).readAsStringSync();
    final namespace = RegExp(
      r'namespace = "([^"]+)"',
    ).firstMatch(gradle)!.group(1);
    final activityPackage = RegExp(
      r'package ([^\s]+)',
    ).firstMatch(activity)!.group(1);
    expect(activityPackage, namespace);
  });
}
