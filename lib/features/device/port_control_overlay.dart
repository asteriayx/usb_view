/// Holds temporary port-enable choices while the device command is in flight.
///
/// Device snapshots remain the source of truth. A pending value only overlays
/// the corresponding snapshot value until a matching snapshot confirms it or
/// the caller rolls the command back.
class PortControlOverlay {
  PortControlOverlay({required int portCount})
    : assert(portCount > 0),
      _pending = List<bool?>.filled(portCount, null),
      _errorGenerations = List<int>.filled(portCount, 0);

  final List<bool?> _pending;
  final List<int> _errorGenerations;

  int get portCount => _pending.length;

  void begin(int index, bool enabled) {
    _pending[index] = enabled;
  }

  void beginAll(bool enabled) {
    for (var index = 0; index < portCount; index++) {
      _pending[index] = enabled;
    }
  }

  bool effectiveEnabled(int index, bool snapshotEnabled) {
    return _pending[index] ?? snapshotEnabled;
  }

  bool isPending(int index) => _pending[index] != null;

  /// Clears requests that have appeared in the latest device snapshot.
  void confirm(List<bool> snapshotEnabled) {
    if (snapshotEnabled.length != portCount) {
      throw ArgumentError.value(
        snapshotEnabled.length,
        'snapshotEnabled.length',
        'must equal portCount ($portCount)',
      );
    }

    for (var index = 0; index < portCount; index++) {
      if (_pending[index] == snapshotEnabled[index]) {
        _pending[index] = null;
      }
    }
  }

  /// Drops one optimistic choice and advances its failure animation token.
  void rollback(int index) {
    _pending[index] = null;
    _errorGenerations[index]++;
  }

  /// Drops all optimistic choices and advances each failure animation token.
  void rollbackAll() {
    for (var index = 0; index < portCount; index++) {
      rollback(index);
    }
  }

  int errorGeneration(int index) => _errorGenerations[index];
}
