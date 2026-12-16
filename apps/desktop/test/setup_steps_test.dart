import 'package:flutter_test/flutter_test.dart';
import 'package:livebridge/bridge/models.dart';
import 'package:livebridge/state/route_check.dart';
import 'package:livebridge/state/setup_state.dart';
import 'package:livebridge/state/setup_steps.dart';

import 'harness.dart';

void main() {
  // The fake: a microphone and headphones chosen, captions, no meeting app; the gateway mode without a token.
  testWidgets('after load only steps that need the person are open', (tester) async {
    final c = await pumpApp(tester, openSteps: false);
    expect(c.read(stepStatusesProvider), {
      SetupStepId.language: StepStatus.ready,
      SetupStepId.devices: StepStatus.ready,
      SetupStepId.meetingApp: StepStatus.warning,
      SetupStepId.connection: StepStatus.todo,
    });
    expect(c.read(setupStepsProvider), {SetupStepId.meetingApp, SetupStepId.connection});
  });

  testWidgets('a step that gets worse opens, and one that gets better stays open', (tester) async {
    final c = await pumpApp(tester, openSteps: false);
    final steps = c.read(setupStepsProvider.notifier)..setOpen(SetupStepId.meetingApp, false);
    c.read(setupProvider.notifier).setMic(null);
    await tester.pump();
    expect(c.read(setupStepsProvider), {SetupStepId.devices, SetupStepId.connection});

    // Ready → warning opens too.
    c.read(setupProvider.notifier).setMic('mic1');
    await tester.pump();
    steps.setOpen(SetupStepId.devices, false);
    c.read(setupProvider.notifier).setWearingHeadphones(false);
    await tester.pump();
    expect(c.read(setupStepsProvider), contains(SetupStepId.devices));

    await fillToken();
    expect(c.read(setupStepsProvider), contains(SetupStepId.connection));
  });

  testWidgets('a blocker that clears and comes back opens the step again', (tester) async {
    final c = await pumpApp(tester, openSteps: false);
    final setup = c.read(setupProvider.notifier)..setMode(SessionMode.incoming);
    final steps = c.read(setupStepsProvider.notifier)..setOpen(SetupStepId.meetingApp, false);
    setup.selectSource(100);
    await tester.pump();
    expect(c.read(setupStepsProvider), isNot(contains(SetupStepId.meetingApp)));
    setup.selectSource(null);
    await tester.pump();
    expect(c.read(setupStepsProvider), contains(SetupStepId.meetingApp));
    steps.openAll();
    expect(c.read(setupStepsProvider), SetupStepId.values.toSet());
  });
}
