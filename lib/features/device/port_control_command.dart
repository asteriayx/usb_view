enum PortControlCommand { setEnabled, clearFault }

PortControlCommand selectPortControlCommand({
  required bool enabled,
  required int fault,
}) => enabled && fault != 0
    ? PortControlCommand.clearFault
    : PortControlCommand.setEnabled;
