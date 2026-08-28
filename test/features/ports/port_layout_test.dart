import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/ports/port_layout.dart';

void main() {
  test('portrait phone widths use one column', () {
    for (final width in [360.0, 390.0, 412.0, 599.0]) {
      expect(PortLayout.columnCount(width), 1, reason: 'width=$width');
    }
  });

  test('tablet widths use two columns', () {
    for (final width in [600.0, 700.0, 900.0]) {
      expect(PortLayout.columnCount(width), 2, reason: 'width=$width');
    }
  });

  test('wide Windows desktop uses four columns', () {
    expect(PortLayout.columnCount(1280), 4);
    expect(PortLayout.columnCount(1920), 4);
  });

  test('single-column cards have enough vertical extent', () {
    expect(PortLayout.cardExtent(390), greaterThanOrEqualTo(270));
    expect(PortLayout.cardExtent(700), greaterThanOrEqualTo(260));
  });
}
