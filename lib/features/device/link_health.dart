final class LinkHealth {
  bool telemetryStale = true;
  int consecutiveHeartbeatFailures = 0;

  bool get shouldReconnect => consecutiveHeartbeatFailures >= 3;

  void markTelemetryStale() => telemetryStale = true;

  bool recordHeartbeatFailure() {
    consecutiveHeartbeatFailures++;
    return shouldReconnect;
  }

  void recordHeartbeatSuccess() => consecutiveHeartbeatFailures = 0;

  void recordHealthyTraffic() {
    telemetryStale = false;
    consecutiveHeartbeatFailures = 0;
  }
}
