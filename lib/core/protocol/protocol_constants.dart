abstract final class MessageId {
  static const discover = 0x0001, discoverReply = 0x0002;
  static const getDeviceInfo = 0x0101, getPortStatus = 0x0102;
  static const setPortEnable = 0x0201,
      setAllPorts = 0x0202,
      clearPortFault = 0x0203;
  static const getProtection = 0x0204,
      setProtection = 0x0205,
      getLedConfig = 0x0206,
      setLedConfig = 0x0207;
  static const subscribeTelemetry = 0x0301,
      telemetryReport = 0x0302,
      faultEvent = 0x0303;
  static const getWifiStatus = 0x0401,
      getRuntimeStatus = 0x0402,
      runtimeStatusReport = 0x0403,
      heartbeat = 0x0404,
      deviceEvent = 0x0405,
      restartDevice = 0x0406;
  static const otaGetInfo = 0x0501,
      otaBegin = 0x0502,
      otaChunk = 0x0503,
      otaEnd = 0x0504,
      otaAbort = 0x0505,
      otaStatus = 0x0506;
}

abstract final class OtaProtocol {
  static const maxChunk = 768;
  static const targetModel = 'VL822-USBMON-ESP32S3';
  static const packageMagic = 'USBMONOTA';
  static const packageVersion = 1;
}

abstract final class FrameFlag {
  static const request = 0x01, response = 0x02, event = 0x04, error = 0x08;
}
