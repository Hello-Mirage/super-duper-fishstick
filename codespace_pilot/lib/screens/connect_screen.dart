import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/pilot_controller.dart';
import '../theme/app_theme.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({
    super.key,
    required this.controller,
  });

  final PilotController controller;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  late final TextEditingController _urlController;
  late final TextEditingController _tokenController;
  bool _showSetup = false;

  static const String _setupCommands =
      'pkg install -y python openssh gh\n'
      'gh auth login\n'
      'python3 ~/codespace_pilot/bridge.py';

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.controller.bridgeUrl);
    _tokenController =
        TextEditingController(text: widget.controller.bridgeToken);
    widget.controller.checkTermuxApp();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  void _copySetup() {
    Clipboard.setData(const ClipboardData(text: _setupCommands));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied Termux setup commands')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final termuxStatus = c.termuxInstalled == null
        ? 'Checking Termux...'
        : (c.termuxInstalled! ? 'Termux detected' : 'Termux not detected');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const Text(
          'Pretty plain-text terminal\nfor GitHub Codespaces & AI agents.',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            height: 1.2,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Pair with your local Termux backend to SSH into any Codespace, install Codex, Claude Code, or Gemini Antigravity with one tap, and prompt in clean plain text.',
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 14,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),

        // Step status strip
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.termuxInstalled == true
                            ? AppTheme.success
                            : AppTheme.warning,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        termuxStatus,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: c.openTermuxApp,
                      child: const Text('Open Termux'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13.5,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Termux Bridge URL',
                    hintText: 'ws://127.0.0.1:8765',
                    prefixIcon: Icon(Icons.link_rounded, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _tokenController,
                  obscureText: true,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13.5,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Bridge Token (optional)',
                    hintText: 'Leave blank for loopback-only',
                    prefixIcon: Icon(Icons.key_rounded, size: 18),
                  ),
                ),
                if (c.bannerMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.warning.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      c.bannerMessage!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: c.busyConnectingBridge
                        ? null
                        : () => c.connectBridge(
                              url: _urlController.text,
                              token: _tokenController.text,
                            ),
                    icon: c.busyConnectingBridge
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.terminal_rounded, size: 18),
                    label: Text(
                      c.busyConnectingBridge
                          ? 'Connecting to Termux...'
                          : 'Connect to Termux Bridge',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: c.launchBridgeViaTermux,
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Start in Termux'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: c.startDemoMode,
                        icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                        label: const Text('Try Demo'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Collapsible setup instructions
        Card(
          child: Column(
            children: [
              ListTile(
                title: const Text(
                  'First-time Termux Setup',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  '3 commands inside Termux to enable Codespaces SSH',
                  style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
                trailing: Icon(
                  _showSetup
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                ),
                onTap: () => setState(() => _showSetup = !_showSetup),
              ),
              if (_showSetup)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.terminalBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: const SelectableText(
                          _setupCommands,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            height: 1.55,
                            color: AppTheme.accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Also set allow-external-apps=true inside ~/.termux/termux.properties so the "Start in Termux" button can trigger RUN_COMMAND.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _copySetup,
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('Copy commands'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
