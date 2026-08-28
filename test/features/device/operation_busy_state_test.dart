import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/device/operation_busy_state.dart';

void main() {
  test('tracks each operation independently', () {
    final state = OperationBusyState();
    state.setPort(1, true);

    expect(state.port(1), isTrue);
    expect(state.port(0), isFalse);
    expect(state.led, isFalse);
    expect(state.protection, isFalse);
    expect(state.restart, isFalse);

    state.setPort(1, false);
    state.led = true;
    expect(state.port(1), isFalse);
    expect(state.led, isTrue);
  });

  test('all-port operation affects ports but not other controls', () {
    final state = OperationBusyState()..setAllPorts(true);
    expect(List.generate(4, state.port), everyElement(isTrue));
    expect(state.led, isFalse);
    expect(state.protection, isFalse);
  });
}
