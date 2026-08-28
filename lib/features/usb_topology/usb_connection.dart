enum UsbLinkSpeed {
  disconnected,
  low,
  full,
  high,
  superSpeed,
  superSpeedPlus,
  unknown;

  String get protocolLabel => switch (this) {
    disconnected => '未连接',
    low || full => 'USB 1.x',
    high => 'USB 2.0',
    superSpeed => 'USB 3.x',
    superSpeedPlus => 'USB 3.2',
    unknown => '未知协议',
  };

  String get rateLabel => switch (this) {
    disconnected => '--',
    low => '1.5 Mb/s',
    full => '12 Mb/s',
    high => '480 Mb/s',
    superSpeed => '5 Gb/s',
    superSpeedPlus => '10 Gb/s 以上',
    unknown => '速率未知',
  };
}

final class UsbPortConnection {
  const UsbPortConnection({
    required this.hubId,
    required this.hubPortNumber,
    required this.speed,
    required this.connected,
    this.vendorId = 0,
    this.productId = 0,
    this.deviceName = '',
    this.readBytesPerSec = 0,
    this.writeBytesPerSec = 0,
  });

  final String hubId;
  final int hubPortNumber;
  final UsbLinkSpeed speed;
  final bool connected;
  final int vendorId;
  final int productId;
  final String deviceName;
  final int readBytesPerSec;
  final int writeBytesPerSec;
}

final class DiskIoSnapshot {
  const DiskIoSnapshot({
    required this.diskNumber,
    required this.readBytes,
    required this.writeBytes,
    this.instanceId = '',
    this.vidPid = '',
  });

  final int diskNumber;
  final int readBytes;
  final int writeBytes;
  final String instanceId;
  final String vidPid; // e.g. "VID_0951&PID_1666"
}

final class UsbHubSnapshot {
  const UsbHubSnapshot({
    required this.id,
    required this.name,
    required this.vendorId,
    required this.productId,
    required this.ports,
  });

  final String id;
  final String name;
  final int vendorId;
  final int productId;
  final List<UsbPortConnection> ports;

  bool get isVl822 => vendorId == 0x2109 && productId == 0x0822;
  bool get isViaLabsHub => vendorId == 0x2109;
}
