import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/ports/uptime_format.dart';

void main() {
  test('formats uptime to hours minutes and seconds', () {
    expect(formatUptime(0), '00:00:00');
    expect(formatUptime(3723000), '01:02:03');
    expect(formatUptime(360123000), '100:02:03');
  });
}
