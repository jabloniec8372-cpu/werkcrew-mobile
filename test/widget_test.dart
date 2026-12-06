import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:werkcrew_mobilewc/app.dart';
import 'package:werkcrew_mobilewc/data/demo_fixture.dart';
import 'package:werkcrew_mobilewc/data/demo_field_repository.dart';
import 'package:werkcrew_mobilewc/data/m2_unavailable_today_client.dart';
import 'package:werkcrew_mobilewc/domain/field_models.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester,
    DemoFieldRepository repository,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 920));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(WerkcrewApp(repository: repository));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the Today plan and truthful demo indicator', (
    tester,
  ) async {
    final repository = DemoFieldRepository(
      now: () => DateTime(2026, 9, 13, 8, 5),
    );
    await pumpApp(tester, repository);

    expect(find.text('WERKcrew'), findsOneWidget);
    expect(find.text('Field'), findsOneWidget);
    expect(find.text('DEMO — LOCAL FIELD DATA'), findsOneWidget);
    expect(find.text('Anna Fischer'), findsOneWidget);
    expect(find.text('Bathroom renovation'), findsOneWidget);
    expect(find.text('DEMO FIXTURE'), findsOneWidget);
    expect(find.byKey(const Key('demoAssignmentLabel')), findsOneWidget);
    expect(find.text('Waterproofing'), findsOneWidget);
    expect(find.text('07:00–15:00'), findsOneWidget);
    expect(find.text("I'M ON MY WAY"), findsOneWidget);
  });

  testWidgets('backend receipt appears only after authoritative response', (
    tester,
  ) async {
    final reporter = _CompletingReporter();
    final repository = DemoFieldRepository(
      now: () => DateTime.parse('2026-09-14T08:05:00+02:00'),
      sickTodayReporter: reporter,
      canonicalPlanDayIds: const {
        DemoFixture.workerId: DemoFixture.planDayId,
      },
      eventIdFactory: () => '018f6f3e-7c45-7ac8-b0b6-6f1f93194c21',
    );
    await pumpApp(tester, repository);

    expect(find.byKey(const Key('backendReceipt')), findsNothing);
    final sickButton = find.byKey(const Key('sickTodayButton'));
    await tester.ensureVisible(sickButton);
    await tester.tap(sickButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmSickButton')));
    await tester.pump();

    expect(find.byKey(const Key('sickSendingStatus')), findsOneWidget);
    expect(find.byKey(const Key('backendReceipt')), findsNothing);
    expect(
      repository.snapshot.worker.availability,
      WorkerAvailability.available,
    );

    reporter.complete(
      SickTodayReportResult(
        status: SickTodayReportStatus.backendConfirmed,
        message: 'WERKcrew confirmed your sick-today report.',
        receipt: BackendFieldReceipt(
          eventId: reporter.request!.eventId,
          serverEventId: '6a166438-239d-4b0a-8277-d613db328547',
          outcome: 'APPLIED',
          replayed: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('backendReceipt')), findsOneWidget);
    expect(find.text('BACKEND CONFIRMED'), findsOneWidget);
    expect(find.text('APPLIED · ORIGINAL RECEIPT'), findsOneWidget);
    expect(
      repository.snapshot.worker.availability,
      WorkerAvailability.unavailableToday,
    );
    expect(
      repository.snapshot.events.first.source,
      AttributionSource.backendConfirmed,
    );
  });

  testWidgets('records on-my-way status in local activity', (tester) async {
    final repository = DemoFieldRepository(
      now: () => DateTime(2026, 9, 13, 8, 5),
    );
    await pumpApp(tester, repository);

    await tester.tap(find.byKey(const Key('onWayButton')));
    await tester.pumpAndSettle();

    expect(find.text('ON MY WAY'), findsWidgets);
    expect(repository.snapshot.plan.status, DayPlanStatus.onMyWay);
    expect(repository.snapshot.events.first.title, 'On my way');
  });

  testWidgets('sick transition replaces active departure state', (
    tester,
  ) async {
    final repository = DemoFieldRepository(
      now: () => DateTime(2026, 9, 13, 8, 5),
    );
    await pumpApp(tester, repository);

    await tester.tap(find.byKey(const Key('onWayButton')));
    await tester.pumpAndSettle();
    expect(repository.snapshot.plan.status, DayPlanStatus.onMyWay);

    final sickButton = find.byKey(const Key('sickTodayButton'));
    await tester.ensureVisible(sickButton);
    await tester.tap(sickButton);
    await tester.pumpAndSettle();

    expect(find.text('Report sick today?'), findsOneWidget);
    expect(
      repository.snapshot.worker.availability,
      WorkerAvailability.available,
    );

    await tester.tap(find.byKey(const Key('confirmSickButton')));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(find.text('UNAVAILABLE TODAY'), findsOneWidget);
    expect(
      repository.snapshot.worker.availability,
      WorkerAvailability.unavailableToday,
    );
    expect(
      repository.snapshot.plan.status,
      DayPlanStatus.pausedAwaitingWerkcrewUpdate,
    );
    expect(
      repository.snapshot.directive.status,
      DirectiveStatus.inactiveForAvailability,
    );
    expect(repository.snapshot.events.first.title, 'Sick today reported');
    expect(
      repository.snapshot.events.any(
        (event) => event.type == FieldEventType.onMyWay,
      ),
      isTrue,
    );
    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('AWAITING WERKCREW UPDATE'), findsOneWidget);
    expect(find.byKey(const Key('workPausedStatus')), findsOneWidget);
    expect(find.byKey(const Key('onWayButton')), findsNothing);
    expect(find.text('ON MY WAY'), findsNothing);

    await tester.tap(find.text('ACTION REQUIRED'));
    await tester.pumpAndSettle();

    expect(find.text('No action required'), findsOneWidget);
    expect(
      find.text('Review updated assignment before departure'),
      findsNothing,
    );
    expect(find.byKey(const Key('acknowledgeButton')), findsNothing);
  });

  testWidgets('submits a note and returns to Today', (tester) async {
    final repository = DemoFieldRepository(
      now: () => DateTime(2026, 9, 13, 8, 5),
    );
    await pumpApp(tester, repository);

    final addNoteButton = find.byKey(const Key('addNoteButton'));
    await tester.ensureVisible(addNoteButton);
    await tester.tap(addNoteButton);
    await tester.pumpAndSettle();

    expect(find.text('Add note'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('exceptionDescription')),
      'Access code received from site manager.',
    );
    await tester.tap(find.byKey(const Key('submitExceptionButton')));
    await tester.pumpAndSettle();

    expect(find.text("TODAY'S PLAN"), findsOneWidget);
    expect(repository.snapshot.events.first.title, 'Note added');
    expect(
      repository.snapshot.events.first.detail,
      'Access code received from site manager.',
    );
  });

  testWidgets('acknowledges the directive and records the result', (
    tester,
  ) async {
    final repository = DemoFieldRepository(
      now: () => DateTime(2026, 9, 13, 8, 5),
    );
    await pumpApp(tester, repository);

    await tester.tap(find.text('ACTION REQUIRED'));
    await tester.pumpAndSettle();

    expect(find.text('UPDATED PLAN RECEIVED'), findsOneWidget);
    final acknowledgeButton = find.byKey(const Key('acknowledgeButton'));
    await tester.ensureVisible(acknowledgeButton);
    await tester.tap(acknowledgeButton);
    await tester.pumpAndSettle();

    expect(repository.snapshot.directive.status, DirectiveStatus.acknowledged);
    expect(find.text('ACKED'), findsOneWidget);
    expect(repository.snapshot.events.first.title, 'Updated plan acknowledged');
  });

  testWidgets('worker Calendar shows My Calendar without company access', (
    tester,
  ) async {
    final repository = DemoFieldRepository(
      now: () => DateTime(2026, 9, 13, 8, 5),
    );
    await pumpApp(tester, repository);

    await tester.tap(find.text('CALENDAR'));
    await tester.pumpAndSettle();

    expect(find.text('My calendar'), findsOneWidget);
    expect(
      find.text('Your assignments and availability only.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('calendarViewControl')), findsOneWidget);
    expect(find.byKey(const Key('calendarScopeControl')), findsNothing);
    expect(repository.snapshot.companyCalendarEntries, isEmpty);
  });

  testWidgets('owner can switch from My Calendar to Company Calendar', (
    tester,
  ) async {
    final repository = DemoFieldRepository(
      now: () => DateTime(2026, 9, 13, 8, 5),
    );
    await repository.switchDemoUser(DemoFieldRepository.stefanId);
    await pumpApp(tester, repository);

    await tester.tap(find.text('CALENDAR'));
    await tester.pumpAndSettle();

    expect(find.text('My calendar'), findsOneWidget);
    expect(find.byKey(const Key('calendarScopeControl')), findsOneWidget);
    await tester.tap(find.text('COMPANY'));
    await tester.pumpAndSettle();

    expect(find.text('Company calendar'), findsOneWidget);
    expect(find.byKey(const Key('createOwnerDirectiveButton')), findsOneWidget);
    expect(repository.snapshot.canViewCompanyCalendar, isTrue);
  });

  testWidgets('early leave flow records a received fact without approval', (
    tester,
  ) async {
    final repository = DemoFieldRepository(
      now: () => DateTime(2026, 9, 13, 8, 5),
    );
    await pumpApp(tester, repository);

    final leaveButton = find.byKey(const Key('leaveEarlyButton'));
    await tester.ensureVisible(leaveButton);
    await tester.drag(
      find.byKey(const PageStorageKey('today-scroll')),
      const Offset(0, -140),
    );
    await tester.pumpAndSettle();
    await tester.tap(leaveButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('personalReason')));
    await tester.tap(find.byKey(const Key('submitLeaveEarlyButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('leaveEarlyReceived')), findsOneWidget);
    expect(find.text('RECEIVED BY WERKcrew'), findsOneWidget);
    expect(
      repository.snapshot.worker.availability,
      WorkerAvailability.available,
    );
    expect(
      repository.snapshot.events.first.type,
      FieldEventType.earlyLeaveReported,
    );
  });

  testWidgets(
    'owner directive appears for worker and ACK is delivery receipt',
    (tester) async {
      final repository = DemoFieldRepository(
        now: () => DateTime(2026, 9, 13, 8, 5),
      );
      await repository.switchDemoUser(DemoFieldRepository.stefanId);
      await repository.createOwnerDirective(
        workerId: DemoFieldRepository.annaId,
        date: DateTime(2026, 9, 13),
        type: DirectiveType.beAtBase,
        scheduledFor: DateTime(2026, 9, 13, 13, 15),
        note: 'Stefan wants to speak with you.',
      );
      await repository.switchDemoUser(DemoFieldRepository.annaId);
      await pumpApp(tester, repository);

      await tester.tap(find.text('ACTION REQUIRED'));
      await tester.pumpAndSettle();

      expect(find.text('OWNER REQUEST'), findsOneWidget);
      expect(find.textContaining('Be at the base at 13:15.'), findsOneWidget);
      expect(find.textContaining('It does not mean approval.'), findsOneWidget);

      final acknowledge = find.byKey(
        const ValueKey('acknowledgeButton-owner-directive-1'),
      );
      await tester.ensureVisible(acknowledge);
      await tester.tap(acknowledge);
      await tester.pumpAndSettle();

      final ownerDirective = repository.snapshot.directives.firstWhere(
        (directive) => directive.type == DirectiveType.beAtBase,
      );
      expect(ownerDirective.status, DirectiveStatus.acknowledged);
      expect(
        find.text('ACKED — delivery received, not approval.'),
        findsOneWidget,
      );
    },
  );
}

class _CompletingReporter implements UnavailableTodayReporter {
  final _completer = Completer<SickTodayReportResult>();
  M2UnavailableTodayRequest? request;

  @override
  Future<SickTodayReportResult> reportUnavailableToday(
    M2UnavailableTodayRequest request,
  ) {
    this.request = request;
    return _completer.future;
  }

  void complete(SickTodayReportResult result) => _completer.complete(result);
}
