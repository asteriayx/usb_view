enum OtaTransferPhase {
  idle,
  ready,
  uploading,
  verifying,
  rebooting,
  success,
  cancelled,
  failed,
}

final class OtaProgress {
  const OtaProgress({
    this.phase = OtaTransferPhase.idle,
    this.confirmedBytes = 0,
    this.totalBytes = 0,
    this.bytesPerSecond = 0,
    this.message,
  });
  final OtaTransferPhase phase;
  final int confirmedBytes;
  final int totalBytes;
  final double bytesPerSecond;
  final String? message;
  double get fraction => totalBytes == 0 ? 0 : confirmedBytes / totalBytes;
  OtaProgress copyWith({
    OtaTransferPhase? phase,
    int? confirmedBytes,
    int? totalBytes,
    double? bytesPerSecond,
    String? message,
  }) => OtaProgress(
    phase: phase ?? this.phase,
    confirmedBytes: confirmedBytes ?? this.confirmedBytes,
    totalBytes: totalBytes ?? this.totalBytes,
    bytesPerSecond: bytesPerSecond ?? this.bytesPerSecond,
    message: message ?? this.message,
  );
}
