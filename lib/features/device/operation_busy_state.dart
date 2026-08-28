final class OperationBusyState {
  final List<bool> _ports = List<bool>.filled(4, false);
  bool led = false;
  bool protection = false;
  bool restart = false;

  bool port(int index) => _ports[index];

  void setPort(int index, bool value) => _ports[index] = value;

  void setAllPorts(bool value) {
    for (var index = 0; index < _ports.length; index++) {
      _ports[index] = value;
    }
  }

  bool get anyPort => _ports.any((value) => value);
}
