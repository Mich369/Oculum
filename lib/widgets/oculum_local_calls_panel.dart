import 'package:flutter/material.dart';

import '../services/oculum_local_calls.dart';

/// The service belongs to the app so leaving Friends keeps the room available.
class OculumLocalCallsPanel extends StatelessWidget {
  const OculumLocalCallsPanel({
    super.key,
    required this.controller,
    required this.t,
  });

  final OculumLocalCalls controller;
  final String Function(String, String) t;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final running = controller.running;
        final busy = controller.busy;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHigh.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.tertiary.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.forum_outlined, color: colors.tertiary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      running
                          ? t('Salotto locale attivo', 'Local lounge active')
                          : t('Salotto locale', 'Local lounge'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.tertiary,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                t(
                  'Chat e chiamate nel browser, solo su questo PC. Le sessioni '
                      'sono temporanee e senza account. Microfono e webcam restano '
                      'spenti finché li attivi.',
                  'Chat and calls open in the browser on this PC only. Sessions '
                      'are temporary and require no account. Your microphone and '
                      'camera stay off until you turn them on.',
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurface,
                ),
              ),
              if (controller.failed && !busy) ...[
                const SizedBox(height: 6),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    t(
                      'Operazione non riuscita. Riprova.',
                      'The action failed. Try again.',
                    ),
                    style: TextStyle(color: colors.error),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: busy ? null : controller.open,
                    icon: busy
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.open_in_new, size: 18),
                    label: Text(
                      busy
                          ? t('Attendi…', 'Please wait…')
                          : running
                          ? t('Riapri', 'Reopen')
                          : t('Apri Salotto', 'Open lounge'),
                    ),
                  ),
                  if (running)
                    OutlinedButton.icon(
                      onPressed: busy ? null : controller.stop,
                      icon: const Icon(Icons.stop_circle_outlined, size: 18),
                      label: Text(t('Arresta', 'Stop')),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
