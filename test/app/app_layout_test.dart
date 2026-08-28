import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/app/app_layout.dart';

void main() {
  test(
    'uses a navigation rail only when the desktop window is wide enough',
    () {
      expect(AppLayout.useNavigationRail(899), isFalse);
      expect(AppLayout.useNavigationRail(900), isTrue);
      expect(AppLayout.useNavigationRail(1440), isTrue);
    },
  );
}
