enum GlobalPortState { allEnabled, mixed, allDisabled }

GlobalPortState classifyGlobalPortState(Iterable<bool> enabled) {
  final values = enabled.toList(growable: false);
  if (values.isEmpty) return GlobalPortState.allDisabled;
  if (values.every((value) => value)) return GlobalPortState.allEnabled;
  if (values.every((value) => !value)) return GlobalPortState.allDisabled;
  return GlobalPortState.mixed;
}
