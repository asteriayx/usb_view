import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/device/port_control_command.dart';

void main() {
  test('faulted enable uses safe fault recovery', () {
    expect(
      selectPortControlCommand(enabled: true, fault: 1),
      PortControlCommand.clearFault,
    );
  });

  test('healthy enable and every disable use normal enable command', () {
    expect(
      selectPortControlCommand(enabled: true, fault: 0),
      PortControlCommand.setEnabled,
    );
    expect(
      selectPortControlCommand(enabled: false, fault: 1),
      PortControlCommand.setEnabled,
    );
  });
}
