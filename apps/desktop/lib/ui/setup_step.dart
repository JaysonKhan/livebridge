import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/labels.dart';
import '../state/route_check.dart';
import '../state/setup_steps.dart';
import 'adaptive/platform_expander.dart';
import 'theme/tokens.dart';

/// One key per step, so the Start footer can scroll a step into view.
final setupStepKeys = {for (final step in SetupStepId.values) step: GlobalKey(debugLabel: 'step-${step.name}')};

/// "Get ready for the call" and how many steps are ready (have nothing that keeps Start off).
class SetupChecklistHeader extends ConsumerWidget {
  const SetupChecklistHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final statuses = ref.watch(stepStatusesProvider);
    final ready = statuses.values.where((s) => s != StepStatus.todo).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(l.setupChecklistTitle, style: text.titleMedium!.copyWith(color: t.textPrimary)),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            l.setupStepsReady(ready, statuses.length),
            key: const Key('steps-ready'),
            style: text.bodySmall!.copyWith(color: t.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// A step's state as an icon with its own colour and shape, so it never rests on colour alone.
class StepStatusIcon extends StatelessWidget {
  const StepStatusIcon(this.status, {super.key});

  final StepStatus status;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = context.l10n;
    final (icon, color, label) = switch (status) {
      StepStatus.ready => (Icons.check_circle, t.success.foreground, l.stepStatusReady),
      StepStatus.warning => (Icons.warning_amber_rounded, t.caution.foreground, l.stepStatusWarning),
      StepStatus.todo => (Icons.radio_button_unchecked, t.accentText, l.stepStatusTodo),
    };
    return Semantics(
      label: label,
      child: Icon(icon, size: t.isWindows ? 20 : 18, color: color),
    );
  }
}

/// A step of the setup checklist: a card that folds, with the step's state and a one-line summary in its header.
/// Whether it is open lives in [setupStepsProvider], so a step can open itself (or be opened from the Start footer).
///
/// [children] get the card's side padding; [trailing] (nested expanders) spans the card as the routing topics do.
class SetupStep extends ConsumerStatefulWidget {
  SetupStep({
    required this.id,
    required this.title,
    required this.summary,
    required this.children,
    this.trailing = const [],
  }) : super(key: setupStepKeys[id]);

  final SetupStepId id;
  final String title;
  final String summary;
  final List<Widget> children;
  final List<Widget> trailing;

  @override
  ConsumerState<SetupStep> createState() => _SetupStepState();
}

class _SetupStepState extends ConsumerState<SetupStep> {
  final _controller = ExpansibleController();

  @override
  void initState() {
    super.initState();
    if (ref.read(setupStepsProvider).contains(widget.id)) _controller.expand();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(setupStepsProvider.select((open) => open.contains(widget.id)), (_, open) {
      open ? _controller.expand() : _controller.collapse();
    });
    final status = ref.watch(stepStatusesProvider.select((s) => s[widget.id]!));
    final pad = context.tokens.cardPadding;
    return Card(
      child: PlatformExpander(
        controller: _controller,
        leading: StepStatusIcon(status),
        title: widget.title,
        subtitle: widget.summary,
        onExpansionChanged: (open) => ref.read(setupStepsProvider.notifier).setOpen(widget.id, open),
        childrenPadding: const EdgeInsets.only(bottom: 12),
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: pad),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children),
          ),
          ...widget.trailing,
        ],
      ),
    );
  }
}
