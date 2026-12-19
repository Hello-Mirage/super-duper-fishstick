import 'package:flutter/material.dart';

import 'screens/codespaces_screen.dart';
import 'screens/connect_screen.dart';
import 'screens/workspace_screen.dart';
import 'state/pilot_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CodespacePilotApp());
}

class CodespacePilotApp extends StatefulWidget {
  const CodespacePilotApp({super.key});

  @override
  State<CodespacePilotApp> createState() => _CodespacePilotAppState();
}

class _CodespacePilotAppState extends State<CodespacePilotApp> {
  final PilotController _controller = PilotController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Codespace Pilot',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: _PilotShell(controller: _controller),
    );
  }
}

class _PilotShell extends StatelessWidget {
  const _PilotShell({required this.controller});

  final PilotController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final step = controller.step;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.accent,
                  ),
                ),
                const SizedBox(width: 9),
                const Text(
                  'Codespace Pilot',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                if (controller.isDemoMode) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.accentViolet.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'DEMO',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.accentViolet,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              if (step == PilotStep.workspace)
                TextButton(
                  onPressed: controller.disconnectWorkspace,
                  child: const Text('Spaces'),
                )
              else if (step == PilotStep.codespaces)
                TextButton(
                  onPressed: () => controller.goToStep(PilotStep.connect),
                  child: const Text('Bridge'),
                ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(38),
              child: _ProgressRail(
                step: step,
                canOpenCodespaces: controller.canProceedToCodespaces,
                canOpenWorkspace: controller.activeCodespace != null,
                onTapStep: controller.goToStep,
              ),
            ),
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: switch (step) {
              PilotStep.connect => ConnectScreen(
                  key: const ValueKey('connect'),
                  controller: controller,
                ),
              PilotStep.codespaces => CodespacesScreen(
                  key: const ValueKey('codespaces'),
                  controller: controller,
                ),
              PilotStep.workspace => WorkspaceScreen(
                  key: const ValueKey('workspace'),
                  controller: controller,
                ),
            },
          ),
        );
      },
    );
  }
}

class _ProgressRail extends StatelessWidget {
  const _ProgressRail({
    required this.step,
    required this.canOpenCodespaces,
    required this.canOpenWorkspace,
    required this.onTapStep,
  });

  final PilotStep step;
  final bool canOpenCodespaces;
  final bool canOpenWorkspace;
  final ValueChanged<PilotStep> onTapStep;

  @override
  Widget build(BuildContext context) {
    final steps = [
      (PilotStep.connect, '1. Termux', true),
      (PilotStep.codespaces, '2. Codespace', canOpenCodespaces),
      (PilotStep.workspace, '3. Agent', canOpenWorkspace),
    ];

    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.border)),
      ),
      child: Row(
        children: steps.map((item) {
          final (target, label, enabled) = item;
          final active = step == target;
          final done = target.index < step.index;

          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: enabled ? () => onTapStep(target) : null,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            active ? FontWeight.w700 : FontWeight.w500,
                        color: active
                            ? AppTheme.accent
                            : done
                                ? AppTheme.textPrimary
                                : AppTheme.textMuted.withValues(
                                    alpha: enabled ? 0.9 : 0.45,
                                  ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      height: 2,
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: active
                            ? AppTheme.accent
                            : done
                                ? AppTheme.success
                                : Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
