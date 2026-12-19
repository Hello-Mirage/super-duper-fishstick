class Codespace {
  const Codespace({
    required this.name,
    required this.displayName,
    required this.repository,
    required this.state,
    this.machineName,
    this.lastUsedAt,
  });

  final String name;
  final String displayName;
  final String repository;
  final String state;
  final String? machineName;
  final DateTime? lastUsedAt;

  bool get isAvailable => state.toLowerCase() == 'available';
  bool get isShutdown => state.toLowerCase() == 'shutdown';
  bool get isStarting =>
      state.toLowerCase() == 'starting' || state.toLowerCase() == 'queued';

  String get repoShort {
    final parts = repository.split('/');
    return parts.length == 2 ? parts.last : repository;
  }

  factory Codespace.fromJson(Map<String, dynamic> json) {
    final rawName = (json['name'] ?? '').toString();
    final rawDisplay = (json['displayName'] ?? rawName).toString();
    final rawLastUsed = json['lastUsedAt']?.toString();

    return Codespace(
      name: rawName,
      displayName: rawDisplay.isEmpty ? rawName : rawDisplay,
      repository: (json['repository'] ?? 'unknown/repo').toString(),
      state: (json['state'] ?? 'Unknown').toString(),
      machineName: json['machineName']?.toString(),
      lastUsedAt: rawLastUsed == null ? null : DateTime.tryParse(rawLastUsed),
    );
  }

  static List<Codespace> listFromJson(List<dynamic> items) {
    return items
        .whereType<Map<String, dynamic>>()
        .map(Codespace.fromJson)
        .toList();
  }
}
