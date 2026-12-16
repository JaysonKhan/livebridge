import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'connection_state.dart';
import 'host_platform.dart';
import 'route_check.dart';
import 'setup_state.dart';

/// A step's state does not depend on the interface language, so it is worked out with the English strings.
final _english = lookupAppLocalizations(const Locale('en'));

/// The state of each step of the setup checklist.
final stepStatusesProvider = Provider<Map<SetupStepId, StepStatus>>((ref) {
  final issues = setupIssues(
    ref.watch(setupProvider),
    _english,
    ref.watch(hostPlatformProvider),
    connection: ref.watch(connectionProvider),
  );
  return {for (final step in SetupStepId.values) step: stepStatus(step, issues)};
});

/// The steps of the checklist that are open. Once the settings and devices are read, the steps that need the person
/// open; after that a step opens again whenever it gets worse (a device lost, the meeting app quit). A step never
/// folds by itself: only the person folds it.
class SetupStepsNotifier extends Notifier<Set<SetupStepId>> {
  /// The states last seen after loading; null until then.
  Map<SetupStepId, StepStatus>? _seen;

  bool get _loaded => ref.read(setupProvider).loaded && ref.read(connectionProvider).loaded;

  @override
  Set<SetupStepId> build() {
    ref.listen(stepStatusesProvider, (_, now) => _changed(now));
    final now = ref.read(stepStatusesProvider);
    if (!_loaded) return const {};
    _seen = now;
    return _needing(now);
  }

  static Set<SetupStepId> _needing(Map<SetupStepId, StepStatus> statuses) => {
    for (final e in statuses.entries)
      if (e.value != StepStatus.ready) e.key,
  };

  void _changed(Map<SetupStepId, StepStatus> now) {
    if (!_loaded) return;
    final seen = _seen;
    _seen = now;
    final worse = seen == null
        ? _needing(now)
        : {
            for (final step in SetupStepId.values)
              if (now[step]!.index > seen[step]!.index) step,
          };
    if (!state.containsAll(worse)) state = {...state, ...worse};
  }

  void open(SetupStepId step) => setOpen(step, true);

  void setOpen(SetupStepId step, bool open) {
    if (state.contains(step) == open) return;
    state = open ? {...state, step} : ({...state}..remove(step));
  }

  void openAll() => state = SetupStepId.values.toSet();
}

final setupStepsProvider = NotifierProvider<SetupStepsNotifier, Set<SetupStepId>>(SetupStepsNotifier.new);
