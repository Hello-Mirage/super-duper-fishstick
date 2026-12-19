import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/agent_cli.dart';
import '../models/codespace.dart';
import '../models/terminal_entry.dart';
import '../services/ansi_cleaner.dart';
import '../services/bridge_client.dart';
import '../services/demo_backend.dart';
import '../services/termux_intent_service.dart';

enum PilotStep {
  connect,
  codespaces,
  workspace,
}

enum SshStage {
  idle,
  opening,
  waking,
  connected,
  disconnected,
}

class PilotController extends ChangeNotifier {
  PilotController() {
    _bridgeSub = _bridge.events.listen(_handleEvent);
    _demoSub = _demo.events.listen(_handleEvent);
  }

  final TermuxIntentService _termux = TermuxIntentService();
  final BridgeClient _bridge = BridgeClient();
  final DemoBackend _demo = DemoBackend();

  StreamSubscription<Map<String, dynamic>>? _bridgeSub;
  StreamSubscription<Map<String, dynamic>>? _demoSub;

  // Navigation
  PilotStep step = PilotStep.connect;

  // Step 1: Termux bridge & environment
  String bridgeUrl = 'ws://127.0.0.1:8765';
  String bridgeToken = '';
  bool isDemoMode = false;
  bool bridgeConnected = false;
  bool busyConnectingBridge = false;
  bool? termuxInstalled;
  bool hasGh = false;
  bool hasSsh = false;
  bool ghAuthed = false;
  String? ghUser;
  String? envError;
  String? bannerMessage;

  // Step 2: Codespaces list & SSH progress
  bool loadingCodespaces = false;
  List<Codespace> codespaces = const [];
  String searchQuery = '';
  Codespace? activeCodespace;
  SshStage sshStage = SshStage.idle;
  String sshStatusMessage = 'Not connected';

  // Step 3: Agents & plain-text terminal stream
  final Map<AgentId, AgentInstallState> agentStates = {
    for (final agent in AgentCli.all) agent.id: AgentInstallState.unknown,
  };
  AgentId? activeAgentId;
  bool plainTextMode = true;
  final List<TerminalEntry> entries = [];

  List<Codespace> get filteredCodespaces {
    final query = searchQuery.trim().toLowerCase();
    if (query.isEmpty) return codespaces;
    return codespaces.where((cs) {
      return cs.displayName.toLowerCase().contains(query) ||
          cs.repository.toLowerCase().contains(query) ||
          cs.name.toLowerCase().contains(query);
    }).toList();
  }

  bool get canProceedToCodespaces => bridgeConnected || isDemoMode;

  Future<void> checkTermuxApp() async {
    termuxInstalled = await _termux.isTermuxInstalled();
    notifyListeners();
  }

  Future<void> openTermuxApp() async {
    final opened = await _termux.openTermux();
    if (!opened) {
      bannerMessage = 'Termux was not found on this device.';
      notifyListeners();
    }
  }

  Future<void> launchBridgeViaTermux() async {
    try {
      await _termux.startBridgeDaemon(token: bridgeToken);
      bannerMessage = 'Sent start command to Termux. Tap Connect in a moment.';
    } catch (e) {
      bannerMessage = 'Could not launch Termux bridge: $e';
    }
    notifyListeners();
  }

  Future<void> connectBridge({required String url, String token = ''}) async {
    bridgeUrl = url.trim();
    bridgeToken = token.trim();
    isDemoMode = false;
    busyConnectingBridge = true;
    bannerMessage = null;
    envError = null;
    notifyListeners();

    try {
      await _bridge.connect(url: bridgeUrl, token: bridgeToken);
      bridgeConnected = true;
      busyConnectingBridge = false;
      _bridge.checkEnv();
      _bridge.listCodespaces();
      step = PilotStep.codespaces;
      loadingCodespaces = true;
      notifyListeners();
    } catch (e) {
      bridgeConnected = false;
      busyConnectingBridge = false;
      bannerMessage =
          'Could not reach Termux bridge at $bridgeUrl ($e). Start bridge.py in Termux or try Demo Mode.';
      notifyListeners();
    }
  }

  void startDemoMode() {
    isDemoMode = true;
    bridgeConnected = false;
    bannerMessage = null;
    envError = null;
    loadingCodespaces = true;
    step = PilotStep.codespaces;
    notifyListeners();
    _demo.checkEnv();
    _demo.listCodespaces();
  }

  void refreshEnvironment() {
    if (isDemoMode) {
      _demo.checkEnv();
    } else if (bridgeConnected) {
      _bridge.checkEnv();
    }
  }

  void refreshCodespaces() {
    loadingCodespaces = true;
    envError = null;
    notifyListeners();
    if (isDemoMode) {
      _demo.listCodespaces();
    } else if (bridgeConnected) {
      _bridge.listCodespaces();
    } else {
      loadingCodespaces = false;
      notifyListeners();
    }
  }

  void updateSearchQuery(String value) {
    searchQuery = value;
    notifyListeners();
  }

  void goToStep(PilotStep target) {
    step = target;
    notifyListeners();
  }

  void connectToCodespace(Codespace cs) {
    activeCodespace = cs;
    activeAgentId = null;
    sshStage = SshStage.opening;
    sshStatusMessage = 'Starting SSH to ${cs.displayName}...';
    entries.clear();
    _appendEntry(
      EntryKind.system,
      'Connecting to ${cs.repository} (${cs.name}) via Termux...',
    );
    step = PilotStep.workspace;
    notifyListeners();

    if (isDemoMode) {
      _demo.sshConnect(cs.name);
    } else if (bridgeConnected) {
      _bridge.sshConnect(cs.name);
    }
  }

  void disconnectWorkspace() {
    if (!isDemoMode && bridgeConnected) {
      _bridge.disconnectSsh();
    }
    sshStage = SshStage.disconnected;
    activeAgentId = null;
    _appendEntry(EntryKind.system, 'SSH session closed.');
    step = PilotStep.codespaces;
    notifyListeners();
  }

  void installAgent(AgentCli agent) {
    agentStates[agent.id] = AgentInstallState.installing;
    _appendEntry(
      EntryKind.system,
      'Installing ${agent.name} (${agent.installCommand})',
    );
    _dispatchRaw('${agent.installCommand}\n');
    notifyListeners();

    if (isDemoMode) {
      Future.delayed(const Duration(milliseconds: 1250), () {
        agentStates[agent.id] = AgentInstallState.installed;
        notifyListeners();
      });
    }
  }

  void launchAgent(AgentCli agent) {
    activeAgentId = agent.id;
    agentStates[agent.id] = AgentInstallState.running;
    _appendEntry(
      EntryKind.system,
      'Launching ${agent.name} (${agent.launchCommand})...',
    );
    _dispatchRaw('${agent.launchCommand}\n');
    notifyListeners();
  }

  void sendPrompt(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    _appendEntry(EntryKind.userPrompt, clean);
    _dispatchRaw('$clean\n');
    notifyListeners();
  }

  void sendCtrlC() {
    _appendEntry(EntryKind.system, 'Sent Ctrl+C interrupt');
    _dispatchRaw('\x03');
    notifyListeners();
  }

  void sendQuickAction(String text) {
    if (text == 'CTRL_C') {
      sendCtrlC();
      return;
    }
    sendPrompt(text);
  }

  void togglePlainTextMode() {
    plainTextMode = !plainTextMode;
    notifyListeners();
  }

  void clearStream() {
    entries.clear();
    notifyListeners();
  }

  String exportTranscript() {
    final buffer = StringBuffer();
    for (final entry in entries) {
      switch (entry.kind) {
        case EntryKind.userPrompt:
          buffer.writeln('> ${entry.text}');
        case EntryKind.system:
          buffer.writeln('[${entry.text}]');
        case EntryKind.error:
          buffer.writeln('[error] ${entry.text}');
        case EntryKind.output:
          buffer.writeln(entry.text);
      }
    }
    return buffer.toString().trim();
  }

  void _dispatchRaw(String raw) {
    if (isDemoMode) {
      _demo.simulateInput(raw);
    } else if (bridgeConnected) {
      _bridge.sendInput(raw);
    } else {
      _appendEntry(EntryKind.error, 'Not connected to Termux bridge.');
    }
  }

  void _handleEvent(Map<String, dynamic> event) {
    final type = event['type']?.toString();
    switch (type) {
      case 'env':
        hasGh = event['hasGh'] == true;
        hasSsh = event['hasSsh'] == true;
        ghAuthed = event['ghAuthed'] == true;
        ghUser = event['ghUser']?.toString();
        envError = event['ghError']?.toString();
        notifyListeners();

      case 'codespaces':
        loadingCodespaces = false;
        final err = event['error']?.toString();
        if (err != null && err.isNotEmpty) {
          envError = err;
        }
        final rawItems = event['items'];
        if (rawItems is List<dynamic>) {
          codespaces = Codespace.listFromJson(rawItems);
        }
        notifyListeners();

      case 'status':
        final stage = event['stage']?.toString() ?? '';
        final message = event['message']?.toString() ?? '';
        sshStatusMessage = message;
        if (stage == 'opening') {
          sshStage = SshStage.opening;
        } else if (stage == 'waking') {
          sshStage = SshStage.waking;
        } else if (stage == 'connected') {
          sshStage = SshStage.connected;
        } else if (stage == 'disconnected') {
          sshStage = SshStage.disconnected;
        }
        if (message.isNotEmpty) {
          _appendEntry(EntryKind.system, message);
        }
        notifyListeners();

      case 'output':
        final raw = event['data']?.toString() ?? '';
        final text = plainTextMode ? AnsiCleaner.strip(raw) : raw;
        if (text.trim().isEmpty) return;
        _appendOutput(text);
        _inferInstalledAgent(text);
        notifyListeners();

      case 'error':
        final msg = event['message']?.toString() ?? 'Unknown error';
        _appendEntry(EntryKind.error, msg);
        bannerMessage = msg;
        notifyListeners();

      case 'bridge_closed':
        bridgeConnected = false;
        sshStage = SshStage.disconnected;
        bannerMessage = event['message']?.toString() ?? 'Bridge disconnected.';
        _appendEntry(EntryKind.system, bannerMessage!);
        notifyListeners();
    }
  }

  void _inferInstalledAgent(String chunk) {
    final lower = chunk.toLowerCase();
    for (final agent in AgentCli.all) {
      if (agentStates[agent.id] == AgentInstallState.installing) {
        if (lower.contains('installed') ||
            lower.contains('added ') ||
            lower.contains('changed ') ||
            lower.contains('up to date') ||
            lower.contains('successfully')) {
          agentStates[agent.id] = AgentInstallState.installed;
        }
      }
    }
  }

  void _appendEntry(EntryKind kind, String text) {
    entries.add(TerminalEntry(kind: kind, text: text.trimRight()));
    if (entries.length > 400) {
      entries.removeRange(0, entries.length - 400);
    }
  }

  void _appendOutput(String chunk) {
    final cleaned = chunk.trimRight();
    if (cleaned.isEmpty) return;
    if (entries.isNotEmpty && entries.last.kind == EntryKind.output) {
      final combined = '${entries.last.text}\n$cleaned';
      if (combined.length < 3200) {
        entries[entries.length - 1] = entries.last.copyWith(text: combined);
        return;
      }
    }
    _appendEntry(EntryKind.output, cleaned);
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    _demoSub?.cancel();
    _bridge.dispose();
    _demo.dispose();
    super.dispose();
  }
}
