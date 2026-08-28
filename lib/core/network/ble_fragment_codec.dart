const bleFragmentMagic = 0xb1;
const bleFragmentHeaderSize = 7;

List<List<int>> encodeBleFragments(
  List<int> frame, {
  required int transferId,
  required int mtuPayload,
}) {
  if (frame.isEmpty ||
      frame.length > 0xffff ||
      mtuPayload <= bleFragmentHeaderSize) {
    return const [];
  }
  final chunkSize = mtuPayload - bleFragmentHeaderSize;
  final count = (frame.length + chunkSize - 1) ~/ chunkSize;
  if (count > 0xff) return const [];
  return List.generate(count, (index) {
    final start = index * chunkSize;
    final end = (start + chunkSize).clamp(0, frame.length);
    return [
      bleFragmentMagic,
      transferId & 0xff,
      (transferId >> 8) & 0xff,
      index,
      count,
      frame.length & 0xff,
      (frame.length >> 8) & 0xff,
      ...frame.sublist(start, end),
    ];
  });
}

final class BleFragmentDecoder {
  BleFragmentDecoder({this.timeoutMilliseconds = 1500});
  final int timeoutMilliseconds;
  int? _transferId, _count, _total, _lastActivity;
  int _nextIndex = 0;
  final List<int> _buffer = [];
  bool get active => _transferId != null;

  void reset() {
    _transferId = _count = _total = _lastActivity = null;
    _nextIndex = 0;
    _buffer.clear();
  }

  void expire(int nowMilliseconds) {
    final last = _lastActivity;
    if (last != null && nowMilliseconds - last > timeoutMilliseconds) reset();
  }

  List<int>? add(List<int> fragment, {required int nowMilliseconds}) {
    expire(nowMilliseconds);
    if (fragment.length <= bleFragmentHeaderSize ||
        fragment[0] != bleFragmentMagic) {
      reset();
      return null;
    }
    final transferId = fragment[1] | (fragment[2] << 8);
    final index = fragment[3], count = fragment[4];
    final total = fragment[5] | (fragment[6] << 8);
    if (count == 0 || index >= count || total == 0) {
      reset();
      return null;
    }
    if (index == 0) {
      reset();
      _transferId = transferId;
      _count = count;
      _total = total;
    } else if (!active ||
        transferId != _transferId ||
        index != _nextIndex ||
        count != _count ||
        total != _total) {
      reset();
      return null;
    }
    if (index != _nextIndex || _buffer.length + fragment.length - 7 > total) {
      reset();
      return null;
    }
    _buffer.addAll(fragment.skip(bleFragmentHeaderSize));
    _nextIndex++;
    _lastActivity = nowMilliseconds;
    if (_nextIndex != count) return null;
    if (_buffer.length != total) {
      reset();
      return null;
    }
    final completed = List<int>.from(_buffer);
    reset();
    return completed;
  }
}
