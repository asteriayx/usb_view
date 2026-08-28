bool isRetryableBleConnectionError(Object error) {
  final text = error.toString().toLowerCase();
  return text.contains('android-code: 133') ||
      text.contains('android_specific_error') && text.contains('133') ||
      text.contains('android-specific-error') && text.contains('133');
}
