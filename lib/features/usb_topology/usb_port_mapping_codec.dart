abstract final class UsbPortMappingCodec {
  static String encode(List<int> mapping) {
    if (!_valid(mapping)) {
      throw const FormatException('端口映射必须是 1 到 4 的不重复排列');
    }
    return mapping.join(',');
  }

  static List<int>? decode(String? value) {
    if (value == null || value.isEmpty) return null;
    final mapping = value.split(',').map(int.tryParse).toList(growable: false);
    if (mapping.any((item) => item == null)) return null;
    final parsed = mapping.cast<int>();
    return _valid(parsed) ? parsed : null;
  }

  static bool _valid(List<int> mapping) =>
      mapping.length == 4 &&
      mapping.toSet().length == 4 &&
      mapping.every((port) => port >= 1 && port <= 4);
}
