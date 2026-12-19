import 'package:flutter/material.dart';

import '../models/codespace.dart';
import '../state/pilot_controller.dart';
import '../theme/app_theme.dart';

class CodespacesScreen extends StatelessWidget {
  const CodespacesScreen({
    super.key,
    required this.controller,
  });

  final PilotController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final items = c.filteredCodespaces;

    return RefreshIndicator(
      onRefresh: () async {
        c.refreshEnvironment();
        c.refreshCodespaces();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose a Codespace',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Tap any workspace to progressively SSH in via Termux.',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh Codespaces',
                onPressed: c.loadingCodespaces ? null : c.refreshCodespaces,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Environment readiness pills
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _EnvPill(
                label: c.isDemoMode ? 'Demo Backend' : 'Termux Live',
                ok: c.isDemoMode || c.bridgeConnected,
              ),
              _EnvPill(label: 'gh CLI', ok: c.hasGh),
              _EnvPill(label: 'ssh', ok: c.hasSsh),
              _EnvPill(
                label: c.ghAuthed
                    ? 'GitHub @${c.ghUser ?? 'authed'}'
                    : 'GitHub Auth',
                ok: c.ghAuthed,
              ),
            ],
          ),
          const SizedBox(height: 14),

          TextField(
            onChanged: c.updateSearchQuery,
            decoration: const InputDecoration(
              hintText: 'Filter by repository or codespace name...',
              prefixIcon: Icon(Icons.search_rounded, size: 19),
            ),
          ),
          if (c.envError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceAlt,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.danger.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                c.envError!,
                style: const TextStyle(fontSize: 12.5, color: AppTheme.danger),
              ),
            ),
          ],
          const SizedBox(height: 14),

          if (c.loadingCodespaces)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (items.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      color: AppTheme.textMuted,
                      size: 32,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'No matching Codespaces found',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Pull to refresh or make sure `gh auth login` has codespace scope.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: c.refreshCodespaces,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          else
            ...items.map(
              (cs) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _CodespaceCard(
                  codespace: cs,
                  onTap: () => c.connectToCodespace(cs),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EnvPill extends StatelessWidget {
  const _EnvPill({
    required this.label,
    required this.ok,
  });

  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppTheme.success : AppTheme.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.schedule_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CodespaceCard extends StatelessWidget {
  const _CodespaceCard({
    required this.codespace,
    required this.onTap,
  });

  final Codespace codespace;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stateColor = codespace.isAvailable
        ? AppTheme.success
        : codespace.isStarting
            ? AppTheme.warning
            : AppTheme.textMuted;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border),
                ),
                child: const Icon(
                  Icons.dns_rounded,
                  color: AppTheme.accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      codespace.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      codespace.repository,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: stateColor,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          codespace.state,
                          style: TextStyle(
                            fontSize: 12,
                            color: stateColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (codespace.machineName != null) ...[
                          const Text(
                            ' · ',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                          Flexible(
                            child: Text(
                              codespace.machineName!,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: AppTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
