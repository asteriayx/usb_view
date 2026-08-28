import 'package:flutter_test/flutter_test.dart';
import 'package:vl822_usb_monitor/features/device/link_health.dart';

void main() {
  test('telemetry timeout marks data stale without requesting reconnect', () {
    final health = LinkHealth();

    health.markTelemetryStale();

    expect(health.telemetryStale, isTrue);
    expect(health.shouldReconnect, isFalse);
  });

  test('third consecutive heartbeat failure requests reconnect', () {
    final health = LinkHealth();

    expect(health.recordHeartbeatFailure(), isFalse);
    expect(health.recordHeartbeatFailure(), isFalse);
    expect(health.recordHeartbeatFailure(), isTrue);
    expect(health.consecutiveHeartbeatFailures, 3);
  });

  test('healthy traffic resets stale and heartbeat failures', () {
    final health = LinkHealth()..markTelemetryStale();
    health.recordHeartbeatFailure();
    health.recordHeartbeatFailure();

    health.recordHealthyTraffic();

    expect(health.telemetryStale, isFalse);
    expect(health.consecutiveHeartbeatFailures, 0);
    expect(health.shouldReconnect, isFalse);
  });

  test('heartbeat success resets failures but not telemetry freshness', () {
    final health = LinkHealth()..markTelemetryStale();
    health.recordHeartbeatFailure();

    health.recordHeartbeatSuccess();

    expect(health.consecutiveHeartbeatFailures, 0);
    expect(health.telemetryStale, isTrue);
  });
}
