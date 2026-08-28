abstract final class LedConfigCodec {
  static bool decode(List<int> payload) {
    if (payload.length != 1 || payload.first > 1) {
      throw const FormatException('LED 配置响应无效');
    }
    return payload.first == 1;
  }
}
