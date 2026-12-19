import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/agent_cli.dart';
import '../models/terminal_entry.dart';
import '../state/pilot_controller.dart';
import '../theme/app_theme.dart';

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({
    super.key,
    required this.controller,
  });

  final PilotController controller;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  final TextEditingController _promptController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  int _lastEntryCount = 0;
  int _lastTailLength = 0;

  static const List<(String label, String payload)> _quickActions = [
    ('Continue', 'Continue from where you left off'),
    ('Run tests', 'Run the test suite and summarize any failures'),
    ('Git diff', 'git diff --stat'),
    ('Ctrl+C', 'CTRL_C'),
    ('exit', 'exit'),
  ];

  @override
  void dispose() {
    _promptController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _maybeAutoScroll() {
    final entries = widget.controller.entries;
    final tailLen = entries.isEmpty ? 0 : entries.last.text.length;
    if (entries.length == _lastEntryCount && tailLen == _lastTailLength) {
      return;
    }
    _lastEntryCount = entries.length;
    _lastTailLength = tailLen;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  void _submitPrompt() {
    final text = _promptController.text;
    if (text.trim().isEmpty) return;
    widget.controller.sendPrompt(text);
    _promptController.clear();
  }

  void _copyAll() {
    final transcript = widget.controller.exportTranscript();
    if (transcript.isEmpty) return;
    Clipboard.setData(ClipboardData(text: transcript));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied plain-text transcript')),
    );
  }

  void _showAgentSheet(AgentCli agent) {
    final state =
        widget.controller.agentStates[agent.id] ?? AgentInstallState.unknown;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: agent.accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${agent.name} · ${agent.vendor}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  agent.description,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Install command',
                  style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.terminalBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: SelectableText(
                    agent.installCommand,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12.5,
                      color: agent.accent,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          widget.controller.installAgent(agent);
                        },
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: Text(
                          state == AgentInstallState.installed
                              ? 'Reinstall'
                              : 'Install CLI',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          widget.controller.launchAgent(agent);
                        },
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: Text('Launch ${agent.launchCommand}'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    _maybeAutoScroll();

    final cs = c.activeCodespace;
    final statusColor = switch (c.sshStage) {
      SshStage.connected => AppTheme.success,
      SshStage.opening || SshStage.waking => AppTheme.warning,
      SshStage.idle || SshStage.disconnected => AppTheme.textMuted,
    };

    return Column(
      children: [
        // Compact SSH status & actions bar
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            border: Border(bottom: BorderSide(color: AppTheme.border)),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cs?.displayName ?? 'Workspace',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      c.sshStatusMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: c.plainTextMode
                    ? 'Plain text mode (tap for raw)'
                    : 'Raw mode (tap for plain text)',
                onPressed: c.togglePlainTextMode,
                icon: Icon(
                  c.plainTextMode
                      ? Icons.text_fields_rounded
                      : Icons.code_rounded,
                  size: 19,
                  color: c.plainTextMode ? AppTheme.accent : AppTheme.textMuted,
                ),
              ),
              IconButton(
                tooltip: 'Copy transcript',
                onPressed: _copyAll,
                icon: const Icon(Icons.copy_rounded, size: 18),
              ),
              IconButton(
                tooltip: 'Clear screen',
                onPressed: c.clearStream,
                icon: const Icon(Icons.delete_sweep_rounded, size: 19),
              ),
            ],
          ),
        ),

        // One-tap AI CLI installer / launcher bar
        SizedBox(
          height: 54,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: AgentCli.all.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final agent = AgentCli.all[index];
              final state =
                  c.agentStates[agent.id] ?? AgentInstallState.unknown;
              final isActive = c.activeAgentId == agent.id;

              final badge = switch (state) {
                AgentInstallState.installing => 'Installing…',
                AgentInstallState.installed => 'Ready',
                AgentInstallState.running => 'Active',
                AgentInstallState.unknown => 'Install / Run',
              };

              return InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => _showAgentSheet(agent),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: isActive
                        ? agent.accent.withValues(alpha: 0.2)
                        : AppTheme.surfaceAlt,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isActive
                          ? agent.accent
                          : AppTheme.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (state == AgentInstallState.installing)
                        SizedBox(
                          width: 11,
                          height: 11,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            color: agent.accent,
                          ),
                        )
                      else
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: agent.accent,
                          ),
                        ),
                      const SizedBox(width: 7),
                      Text(
                        agent.shortLabel,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        badge,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Distraction-free plain-text stream
        Expanded(
          child: Container(
            width: double.infinity,
            color: AppTheme.terminalBg,
            child: c.entries.isEmpty
                ? const Center(
                    child: Text(
                      'Waiting for SSH output…',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        color: AppTheme.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                    itemCount: c.entries.length,
                    itemBuilder: (context, index) {
                      return _TerminalEntryTile(entry: c.entries[index]);
                    },
                  ),
          ),
        ),

        // Quick action chips + sticky prompt composer
        SafeArea(
          top: false,
          child: Container(
            decoration: const BoxDecoration(
              color: AppTheme.surface,
              border: Border(top: BorderSide(color: AppTheme.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 42,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    itemCount: _quickActions.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final (label, payload) = _quickActions[index];
                      return ActionChip(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: AppTheme.surfaceAlt,
                        side: const BorderSide(color: AppTheme.border),
                        label: Text(
                          label,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () => c.sendQuickAction(payload),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _promptController,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _submitPrompt(),
                          style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.35,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Give the agent instructions…',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _submitPrompt,
                          child: const Icon(Icons.arrow_upward_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TerminalEntryTile extends StatelessWidget {
  const _TerminalEntryTile({required this.entry});

  final TerminalEntry entry;

  @override
  Widget build(BuildContext context) {
    switch (entry.kind) {
      case EntryKind.system:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            '· ${entry.text}',
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.5,
              color: AppTheme.textMuted,
              height: 1.45,
            ),
          ),
        );
      case EntryKind.error:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: SelectableText(
            entry.text,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              color: AppTheme.danger,
              height: 1.45,
            ),
          ),
        );
      case EntryKind.userPrompt:
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: AppTheme.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: const Border(
              left: BorderSide(color: AppTheme.accent, width: 3),
            ),
          ),
          child: SelectableText(
            entry.text,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: AppTheme.textPrimary,
              height: 1.4,
            ),
          ),
        );
      case EntryKind.output:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: SelectableText(
            entry.text,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              color: AppTheme.textPrimary,
              height: 1.52,
            ),
          ),
        );
    }
  }
}
