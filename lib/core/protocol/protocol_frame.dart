import 'package:flutter/foundation.dart';

@immutable
final class ProtocolFrame {
  const ProtocolFrame({
    required this.flags,
    required this.messageId,
    required this.sequence,
    required this.payload,
  });
  final int flags;
  final int messageId;
  final int sequence;
  final List<int> payload;

  @override
  bool operator ==(Object other) =>
      other is ProtocolFrame &&
      flags == other.flags &&
      messageId == other.messageId &&
      sequence == other.sequence &&
      listEquals(payload, other.payload);
  @override
  int get hashCode =>
      Object.hash(flags, messageId, sequence, Object.hashAll(payload));
}
