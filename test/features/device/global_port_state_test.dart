import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/device/global_port_state.dart';

void main() {
  test('classifies all enabled, all disabled, and mixed outputs', () {
    expect(
      classifyGlobalPortState([true, true, true, true]),
      GlobalPortState.allEnabled,
    );
    expect(
      classifyGlobalPortState([false, false, false, false]),
      GlobalPortState.allDisabled,
    );
    expect(
      classifyGlobalPortState([true, true, true, false]),
      GlobalPortState.mixed,
    );
  });
}
