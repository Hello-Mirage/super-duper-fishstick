import 'package:flutter/material.dart';

enum AgentId {
  codex,
  claudeCode,
  antigravity,
}

enum AgentInstallState {
  unknown,
  installing,
  installed,
  running,
}

class AgentCli {
  const AgentCli({
    required this.id,
    required this.name,
    required this.shortLabel,
    required this.vendor,
    required this.installCommand,
    required this.launchCommand,
    required this.description,
    required this.accent,
  });

  final AgentId id;
  final String name;
  final String shortLabel;
  final String vendor;
  final String installCommand;
  final String launchCommand;
  final String description;
  final Color accent;

  static const List<AgentCli> all = [
    AgentCli(
      id: AgentId.codex,
      name: 'Codex CLI',
      shortLabel: 'Codex',
      vendor: 'OpenAI',
      installCommand: 'npm install -g @openai/codex',
      launchCommand: 'codex',
      description: 'OpenAI coding agent installed globally via npm.',
      accent: Color(0xFF34D399),
    ),
    AgentCli(
      id: AgentId.claudeCode,
      name: 'Claude Code',
      shortLabel: 'Claude',
      vendor: 'Anthropic',
      installCommand: 'curl -fsSL https://claude.ai/install.sh | bash',
      launchCommand: 'claude',
      description: 'Anthropic native terminal coding agent.',
      accent: Color(0xFFF59E0B),
    ),
    AgentCli(
      id: AgentId.antigravity,
      name: 'Gemini Antigravity',
      shortLabel: 'Antigravity',
      vendor: 'Google',
      installCommand: 'curl -fsSL https://antigravity.google/cli/install.sh | bash',
      launchCommand: 'agy',
      description: 'Google Antigravity terminal agent (agy).',
      accent: Color(0xFF60A5FA),
    ),
  ];

  static AgentCli byId(AgentId id) {
    return all.firstWhere((agent) => agent.id == id);
  }
}
