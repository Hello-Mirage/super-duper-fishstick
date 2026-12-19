import 'dart:async';

import '../models/agent_cli.dart';
import '../models/codespace.dart';

/// Simulates the Termux bridge + GitHub Codespaces + AI CLI plain-text loop
/// so users can preview the full mobile experience immediately before pairing Termux.
class DemoBackend {
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();
  final List<Timer> _timers = [];

  Stream<Map<String, dynamic>> get events => _events.stream;

  AgentId? _activeAgent;
  String? _activeCodespace;

  static List<Codespace> get sampleCodespaces => [
        Codespace(
          name: 'super-duper-fishstick-q4x9',
          displayName: 'super-duper-fishstick',
          repository: 'you/super-duper-fishstick',
          state: 'Available',
          machineName: '4-core · 16GB RAM',
          lastUsedAt: DateTime.now().subtract(const Duration(minutes: 12)),
        ),
        Codespace(
          name: 'pocket-api-service-m2v7',
          displayName: 'pocket-api-service',
          repository: 'you/pocket-api-service',
          state: 'Shutdown',
          machineName: '2-core · 8GB RAM',
          lastUsedAt: DateTime.now().subtract(const Duration(hours: 6)),
        ),
        Codespace(
          name: 'mobile-ui-lab-k8p1',
          displayName: 'mobile-ui-lab',
          repository: 'you/mobile-ui-lab',
          state: 'Available',
          machineName: '4-core · 16GB RAM',
          lastUsedAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
      ];

  void _later(int ms, void Function() fn) {
    _timers.add(Timer(Duration(milliseconds: ms), fn));
  }

  void checkEnv() {
    _later(280, () {
      _events.add({
        'type': 'env',
        'hasGh': true,
        'hasSsh': true,
        'ghAuthed': true,
        'ghUser': 'demo-builder',
        'ghError': null,
      });
    });
  }

  void listCodespaces() {
    _later(360, () {
      _events.add({
        'type': 'codespaces',
        'items': sampleCodespaces
            .map(
              (cs) => {
                'name': cs.name,
                'displayName': cs.displayName,
                'repository': cs.repository,
                'state': cs.state,
                'machineName': cs.machineName,
                'lastUsedAt': cs.lastUsedAt?.toIso8601String(),
              },
            )
            .toList(),
        'error': null,
      });
    });
  }

  void sshConnect(String codespaceName) {
    _activeCodespace = codespaceName;
    _activeAgent = null;
    _events.add({
      'type': 'status',
      'stage': 'opening',
      'message': 'Opening SSH tunnel to $codespaceName...',
    });
    _later(450, () {
      _events.add({
        'type': 'status',
        'stage': 'waking',
        'message': 'Verifying container runtime & port forward...',
      });
    });
    _later(950, () {
      _events.add({
        'type': 'status',
        'stage': 'connected',
        'codespace': codespaceName,
        'message': 'SSH session attached (demo mode).',
      });
      _events.add({
        'type': 'output',
        'data':
            'Welcome to GitHub Codespaces ($codespaceName)\n'
            'Connected via Termux bridge (demo simulation).\n'
            'Pick an AI CLI button above to install or launch it.\n',
      });
    });
  }

  void simulateInput(String raw) {
    if (raw == '\x03') {
      _events.add({'type': 'output', 'data': '^C\n'});
      return;
    }

    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;

    // Detect agent install commands
    for (final agent in AgentCli.all) {
      if (trimmed == agent.installCommand) {
        _events.add({
          'type': 'output',
          'data': 'Installing ${agent.name} (${agent.vendor})...\n',
        });
        _later(550, () {
          _events.add({
            'type': 'output',
            'data': 'Downloading package and configuring PATH...\n',
          });
        });
        _later(1150, () {
          _events.add({
            'type': 'output',
            'data':
                '${agent.name} installed. Run "${agent.launchCommand}" or tap Launch.\n',
          });
        });
        return;
      }

      if (trimmed == agent.launchCommand) {
        _activeAgent = agent.id;
        _events.add({
          'type': 'output',
          'data':
              '${agent.name} session ready in ${_activeCodespace ?? 'workspace'}.\n'
              'Type plain-text instructions below and keep iterating.\n',
        });
        return;
      }
    }

    // Standard plain-text agent response simulation
    if (_activeAgent != null) {
      final agent = AgentCli.byId(_activeAgent!);
      _later(380, () {
        _events.add({
          'type': 'output',
          'data':
              '${agent.shortLabel}: Got it — "$trimmed".\n'
              'Inspecting workspace files, planning the smallest clean edit, and checking tests.\n'
              'Send your next instruction whenever ready.\n',
        });
      });
    } else {
      _later(260, () {
        _events.add({
          'type': 'output',
          'data':
              'shell: executed "$trimmed"\n'
              '(Demo mode — connect Termux to run live commands in your Codespace.)\n',
        });
      });
    }
  }

  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    _events.close();
  }
}
