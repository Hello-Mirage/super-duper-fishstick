enum EntryKind {
  system,
  userPrompt,
  output,
  error,
}

class TerminalEntry {
  TerminalEntry({
    required this.kind,
    required this.text,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  final EntryKind kind;
  final String text;
  final DateTime timestamp;

  TerminalEntry copyWith({String? text}) {
    return TerminalEntry(
      kind: kind,
      text: text ?? this.text,
      timestamp: timestamp,
    );
  }
}
