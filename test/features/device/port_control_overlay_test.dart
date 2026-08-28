import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/device/port_control_overlay.dart';

void main() {
  group('PortControlOverlay', () {
    test('begins one port optimistically without changing the other ports', () {
      final overlay = PortControlOverlay(portCount: 4);

      overlay.begin(1, true);

      expect(overlay.effectiveEnabled(0, false), isFalse);
      expect(overlay.effectiveEnabled(1, false), isTrue);
      expect(overlay.isPending(1), isTrue);
      expect(overlay.isPending(0), isFalse);
    });

    test('begins all four ports with the same optimistic value', () {
      final overlay = PortControlOverlay(portCount: 4);

      overlay.beginAll(false);

      for (var index = 0; index < 4; index++) {
        expect(overlay.effectiveEnabled(index, true), isFalse);
        expect(overlay.isPending(index), isTrue);
      }
    });

    test('confirms only pending ports whose snapshot matches the request', () {
      final overlay = PortControlOverlay(portCount: 4)
        ..begin(0, true)
        ..begin(1, false);

      overlay.confirm([true, true, true, true]);

      expect(overlay.isPending(0), isFalse);
      expect(overlay.isPending(1), isTrue);
      expect(overlay.effectiveEnabled(1, true), isFalse);
    });

    test(
      'rollback restores snapshot value and increments error generation',
      () {
        final overlay = PortControlOverlay(portCount: 4)..begin(2, false);
        final generationBefore = overlay.errorGeneration(2);

        overlay.rollback(2);

        expect(overlay.isPending(2), isFalse);
        expect(overlay.effectiveEnabled(2, true), isTrue);
        expect(overlay.errorGeneration(2), generationBefore + 1);
      },
    );

    test(
      'rollback all clears every request and marks every port as failed',
      () {
        final overlay = PortControlOverlay(portCount: 4)..beginAll(true);

        overlay.rollbackAll();

        for (var index = 0; index < 4; index++) {
          expect(overlay.isPending(index), isFalse);
          expect(overlay.errorGeneration(index), 1);
        }
      },
    );
  });
}
