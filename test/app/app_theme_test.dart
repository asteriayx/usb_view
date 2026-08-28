import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/app/app_theme.dart';

void main() {
  test('monitor theme uses fixed warm white and navy palette', () {
    final theme = AppTheme.industrial();
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF5F6F7));
    expect(theme.colorScheme.surface, const Color(0xFFFFFFFF));
    expect(theme.colorScheme.surfaceContainer, const Color(0xFFFFFFFF));
    expect(theme.colorScheme.surfaceContainerHigh, const Color(0xFFEAEDF0));
    expect(theme.colorScheme.primary, const Color(0xFF2457A6));
    expect(theme.colorScheme.tertiary, const Color(0xFF23845A));
    expect(theme.colorScheme.error, const Color(0xFFD83A3A));
    expect(theme.cardTheme.elevation, 0);
  });
}
