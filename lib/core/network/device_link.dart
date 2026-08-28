import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import '../protocol/frame_codec.dart';
import '../protocol/protocol_constants.dart';
import '../protocol/protocol_frame.dart';
import 'udp_discovery_targets.dart';

enum DeviceLinkState { connected, disconnected }

final class DiscoveredDevice {
  const DiscoveredDevice(this.address, this.port, this.mac);
  final InternetAddress address;
  final int port;
  final String mac;
}

class DeviceLink {
  RawDatagramSocket? _udp;
  Socket? _socket;
  StreamSubscription<Uint8List>? _socketSub;
  final _decoder = FrameDecoder();
  final _events = StreamController<ProtocolFrame>.broadcast();
  final _connectionStates = StreamController<DeviceLinkState>.broadcast();
  final Map<int, Completer<ProtocolFrame>> _pending = {};
  int _sequence = 1;
  Stream<ProtocolFrame> get events => _events.stream;
  Stream<DeviceLinkState> get connectionStates => _connectionStates.stream;
  bool get connected => _socket != null;
  DeviceLinkState _lastState = DeviceLinkState.disconnected;

  Future<List<DiscoveredDevice>> discover({
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    _udp = socket;
    socket.broadcastEnabled = true;
    final found = <String, DiscoveredDevice>{};
    final frame = FrameCodec.encode(
      ProtocolFrame(
        flags: FrameFlag.request,
        messageId: MessageId.discover,
        sequence: _sequence++,
        payload: const [],
      ),
    );
    final targets = udpDiscoveryTargets(await localIpv4DiscoveryInterfaces());
    for (final target in targets) {
      socket.send(frame, target, 9993);
    }
    final subscription = socket.listen((event) {
      if (event != RawSocketEvent.read) {
        return;
      }
      final datagram = socket.receive();
      if (datagram == null) {
        return;
      }
      final decoder = FrameDecoder()..add(datagram.data);
      for (final reply in decoder.takeFrames()) {
        if (reply.messageId != MessageId.discoverReply ||
            reply.payload.length < 13) {
          continue;
        }
        final p = reply.payload;
        final mac = p
            .take(6)
            .map((e) => e.toRadixString(16).padLeft(2, '0'))
            .join(':')
            .toUpperCase();
        final address = InternetAddress('${p[6]}.${p[7]}.${p[8]}.${p[9]}');
        final port = p[10] | (p[11] << 8);
        found[address.address] = DiscoveredDevice(address, port, mac);
      }
    });
    await Future<void>.delayed(timeout);
    await subscription.cancel();
    socket.close();
    _udp = null;
    return found.values.toList();
  }

  Future<void> connect(String host, {int port = 8015}) async {
    await disconnect();
    final socket = await Socket.connect(
      host,
      port,
      timeout: const Duration(seconds: 5),
    );
    _socket = socket;
    _publishState(DeviceLinkState.connected);
    socket.setOption(SocketOption.tcpNoDelay, true);
    _socketSub = socket.listen(
      (bytes) {
        _decoder.add(bytes);
        for (final frame in _decoder.takeFrames()) {
          final waiter = _pending.remove(frame.sequence);
          if (waiter != null) {
            waiter.complete(frame);
          } else {
            _events.add(frame);
          }
        }
      },
      onDone: _handleClosed,
      onError: (_) => _handleClosed(),
      cancelOnError: true,
    );
  }

  Future<ProtocolFrame> request(int messageId, List<int> payload) async {
    final socket = _socket;
    if (socket == null) {
      throw const SocketException('ESP32 未连接');
    }
    final sequence = _sequence++;
    final completer = Completer<ProtocolFrame>();
    _pending[sequence] = completer;
    socket.add(
      FrameCodec.encode(
        ProtocolFrame(
          flags: FrameFlag.request,
          messageId: messageId,
          sequence: sequence,
          payload: payload,
        ),
      ),
    );
    await socket.flush();
    try {
      return await completer.future.timeout(const Duration(seconds: 4));
    } finally {
      _pending.remove(sequence);
    }
  }

  void _handleClosed() {
    _socket = null;
    _publishState(DeviceLinkState.disconnected);
    for (final p in _pending.values) {
      if (!p.isCompleted) {
        p.completeError(const SocketException('连接已断开'));
      }
    }
    _pending.clear();
  }

  Future<void> disconnect() async {
    await _socketSub?.cancel();
    await _socket?.close();
    _socket = null;
    _socketSub = null;
    _publishState(DeviceLinkState.disconnected);
  }

  void _publishState(DeviceLinkState state) {
    if (_lastState == state || _connectionStates.isClosed) return;
    _lastState = state;
    _connectionStates.add(state);
  }

  Future<void> dispose() async {
    await disconnect();
    _udp?.close();
    await _events.close();
    await _connectionStates.close();
  }
}
