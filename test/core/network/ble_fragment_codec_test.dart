import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/core/network/ble_fragment_codec.dart';

void main() {
  test('reassembles a multi-fragment frame', () {
    final source = List<int>.generate(180, (index) => index & 0xff);
    final fragments = encodeBleFragments(source, transferId: 9, mtuPayload: 40);
    final decoder = BleFragmentDecoder();
    List<int>? result;
    for (final fragment in fragments) {
      result = decoder.add(fragment, nowMilliseconds: 100) ?? result;
    }
    expect(result, source);
  });

  test('rejects an out-of-order fragment', () {
    final fragments = encodeBleFragments(
      List<int>.filled(80, 7),
      transferId: 3,
      mtuPayload: 30,
    );
    final decoder = BleFragmentDecoder();
    expect(decoder.add(fragments[1], nowMilliseconds: 0), isNull);
    expect(decoder.active, isFalse);
  });

  test('expires an incomplete transfer', () {
    final fragments = encodeBleFragments(
      List<int>.filled(80, 8),
      transferId: 4,
      mtuPayload: 30,
    );
    final decoder = BleFragmentDecoder(timeoutMilliseconds: 500);
    decoder.add(fragments.first, nowMilliseconds: 0);
    decoder.expire(501);
    expect(decoder.active, isFalse);
  });
}
