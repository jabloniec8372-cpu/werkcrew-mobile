import 'package:flutter_test/flutter_test.dart';
import 'package:werkcrew_mobilewc/data/demo_field_repository.dart';
import 'package:werkcrew_mobilewc/domain/field_models.dart';

void main() {
  late DemoFieldRepository repository;

  setUp(() {
    repository = DemoFieldRepository(now: () => DateTime(2026, 9, 13, 8, 5));
  });

  test('starts with the deterministic demo data', () {
    final snapshot = repository.snapshot;

    expect(snapshot.worker.name, 'Anna Fischer');
    expect(snapshot.worker.availability, WorkerAvailability.available);
    expect(snapshot.plan.project, 'Bathroom renovation');
    expect(snapshot.plan.task, 'Waterproofing');
    expect(snapshot.plan.status, DayPlanStatus.ready);
    expect(snapshot.directive.status, DirectiveStatus.pending);
    expect(snapshot.events.single.type, FieldEventType.planReady);
  });

  test('stores each supported human-originated field event locally', () async {
    await repository.markOnMyWay();
    await repository.submitException(
      type: ExceptionReportType.problem,
      description: 'Missing sealant.',
    );
    await repository.submitException(
      type: ExceptionReportType.siteCondition,
      description: 'Substrate is damp.',
    );
    await repository.submitException(
      type: ExceptionReportType.note,
      description: 'Caretaker has the key.',
    );
    await repository.acknowledgeDirective('directive-001');

    expect(repository.snapshot.events.length, 6);
    expect(
      repository.snapshot.events.map((event) => event.type),
      containsAll([
        FieldEventType.onMyWay,
        FieldEventType.problem,
        FieldEventType.siteCondition,
        FieldEventType.note,
        FieldEventType.directiveAcknowledged,
      ]),
    );
  });

  test('idempotent actions do not create duplicate events', () async {
    await repository.markOnMyWay();
    await repository.markOnMyWay();
    await repository.reportSickToday();
    await repository.reportSickToday();
    await repository.acknowledgeDirective('directive-001');
    await repository.acknowledgeDirective('directive-001');

    expect(repository.snapshot.events.length, 3);
    expect(
      repository.snapshot.directive.status,
      DirectiveStatus.inactiveForAvailability,
    );
  });

  test('AVAILABLE transitions to ON MY WAY', () async {
    await repository.markOnMyWay();

    final snapshot = repository.snapshot;
    expect(snapshot.worker.availability, WorkerAvailability.available);
    expect(snapshot.plan.status, DayPlanStatus.onMyWay);
    expect(snapshot.events.first.type, FieldEventType.onMyWay);
  });

  test('ON MY WAY transitions to sick without deleting history', () async {
    await repository.markOnMyWay();
    final onMyWayEventId = repository.snapshot.events.first.id;

    await repository.reportSickToday();

    final snapshot = repository.snapshot;
    expect(snapshot.worker.availability, WorkerAvailability.unavailableToday);
    expect(snapshot.plan.status, DayPlanStatus.pausedAwaitingWerkcrewUpdate);
    expect(snapshot.directive.status, DirectiveStatus.inactiveForAvailability);
    expect(snapshot.events.first.type, FieldEventType.sickToday);
    expect(snapshot.events.any((event) => event.id == onMyWayEventId), isTrue);
  });

  test('problem after sickness does not restore current work state', () async {
    await repository.markOnMyWay();
    await repository.reportSickToday();
    await repository.submitException(
      type: ExceptionReportType.problem,
      description: 'Material damage found on site.',
    );

    final snapshot = repository.snapshot;
    expect(snapshot.events.first.type, FieldEventType.problem);
    expect(snapshot.worker.availability, WorkerAvailability.unavailableToday);
    expect(snapshot.plan.status, DayPlanStatus.pausedAwaitingWerkcrewUpdate);
    expect(snapshot.directive.status, DirectiveStatus.inactiveForAvailability);
    expect(
      snapshot.events.map((event) => event.type),
      containsAllInOrder([
        FieldEventType.problem,
        FieldEventType.sickToday,
        FieldEventType.onMyWay,
        FieldEventType.planReady,
      ]),
    );

    final eventCount = snapshot.events.length;
    await repository.markOnMyWay();
    expect(repository.snapshot.events.length, eventCount);
    expect(
      repository.snapshot.plan.status,
      DayPlanStatus.pausedAwaitingWerkcrewUpdate,
    );
  });

  test('worker calendar contains only the active worker entries', () {
    final snapshot = repository.snapshot;

    expect(snapshot.myCalendarEntries, isNotEmpty);
    expect(
      snapshot.myCalendarEntries.every(
        (entry) => entry.workerId == DemoFieldRepository.annaId,
      ),
      isTrue,
    );
    expect(snapshot.companyCalendarEntries, isEmpty);
    expect(snapshot.canViewCompanyCalendar, isFalse);
  });

  test('owner retains My Calendar and can access Company Calendar', () async {
    await repository.switchDemoUser(DemoFieldRepository.stefanId);

    final snapshot = repository.snapshot;
    expect(snapshot.worker.role, UserRole.owner);
    expect(snapshot.canViewCompanyCalendar, isTrue);
    expect(
      snapshot.myCalendarEntries.every(
        (entry) => entry.workerId == DemoFieldRepository.stefanId,
      ),
      isTrue,
    );
    expect(
      snapshot.companyCalendarEntries.map((entry) => entry.workerId).toSet(),
      containsAll({
        DemoFieldRepository.annaId,
        DemoFieldRepository.stefanId,
        DemoFieldRepository.peterId,
      }),
    );
  });

  test('need to leave early is a received fact, not an approval', () async {
    final leaveAt = DateTime(2026, 9, 13, 14, 30);

    await repository.reportNeedToLeaveEarly(
      leaveAt: leaveAt,
      reason: EarlyLeaveReason.familyEmergency,
    );

    final snapshot = repository.snapshot;
    expect(snapshot.worker.availability, WorkerAvailability.available);
    expect(snapshot.plan.status, DayPlanStatus.ready);
    expect(snapshot.earlyLeaveChange?.effectiveAt, leaveAt);
    expect(snapshot.earlyLeaveChange?.source, AttributionSource.workerReported);
    expect(snapshot.events.first.type, FieldEventType.earlyLeaveReported);
    expect(snapshot.events.first.title, 'Need to leave early received');
    expect(snapshot.events.first.detail, isNot(contains('approval')));
  });

  test('future early leave affects only the remainder of its day', () async {
    var current = DateTime(2026, 9, 13, 8, 5);
    final timedRepository = DemoFieldRepository(now: () => current);
    final leaveAt = DateTime(2026, 9, 13, 14, 30);

    await timedRepository.reportNeedToLeaveEarly(
      leaveAt: leaveAt,
      reason: EarlyLeaveReason.personal,
    );
    expect(
      timedRepository.snapshot.worker.availability,
      WorkerAvailability.available,
    );

    current = DateTime(2026, 9, 13, 14, 30);
    expect(
      timedRepository.snapshot.worker.availability,
      WorkerAvailability.unavailableRemainderOfToday,
    );
    expect(
      timedRepository.snapshot.plan.status,
      DayPlanStatus.pausedAwaitingWerkcrewUpdate,
    );

    current = DateTime(2026, 9, 14, 8);
    expect(
      timedRepository.snapshot.worker.availability,
      WorkerAvailability.available,
    );
    expect(timedRepository.snapshot.earlyLeaveChange, isNull);
  });

  test('owner Be at Base directive appears for the selected worker', () async {
    await repository.switchDemoUser(DemoFieldRepository.stefanId);
    await repository.createOwnerDirective(
      workerId: DemoFieldRepository.annaId,
      date: DateTime(2026, 9, 13),
      type: DirectiveType.beAtBase,
      scheduledFor: DateTime(2026, 9, 13, 13, 15),
      note: 'Stefan wants to speak with you.',
    );
    await repository.switchDemoUser(DemoFieldRepository.annaId);

    final directive = repository.snapshot.directives.firstWhere(
      (candidate) => candidate.type == DirectiveType.beAtBase,
    );
    expect(directive.title, 'OWNER REQUEST');
    expect(directive.message, contains('Be at the base at 13:15.'));
    expect(directive.message, contains('Stefan wants to speak with you.'));
    expect(directive.source, AttributionSource.ownerDirective);
  });

  test('ACK records delivery acknowledgement and not approval', () async {
    await repository.switchDemoUser(DemoFieldRepository.stefanId);
    await repository.createOwnerDirective(
      workerId: DemoFieldRepository.peterId,
      date: DateTime(2026, 9, 13),
      type: DirectiveType.callCustomer,
      note: 'Confirm access time.',
    );
    await repository.switchDemoUser(DemoFieldRepository.peterId);
    final directive = repository.snapshot.directives.single;

    await repository.acknowledgeDirective(directive.id);

    expect(
      repository.snapshot.directives.single.status,
      DirectiveStatus.acknowledged,
    );
    expect(
      repository.snapshot.events.first.detail,
      'Delivery acknowledged: I received this directive. Not approval.',
    );
  });

  test(
    'release after current job removes remaining free availability',
    () async {
      await repository.switchDemoUser(DemoFieldRepository.stefanId);
      await repository.createOwnerDirective(
        workerId: DemoFieldRepository.peterId,
        date: DateTime(2026, 9, 13),
        type: DirectiveType.releaseAfterCurrentJob,
      );
      await repository.switchDemoUser(DemoFieldRepository.peterId);

      final snapshot = repository.snapshot;
      final todayEntries = snapshot.myCalendarEntries.where(
        (entry) =>
            entry.start.year == 2026 &&
            entry.start.month == 9 &&
            entry.start.day == 13,
      );
      expect(
        todayEntries.any((entry) => entry.type == CalendarEntryType.available),
        isFalse,
      );
      final released = todayEntries.singleWhere(
        (entry) => entry.type == CalendarEntryType.ownerReleased,
      );
      expect(released.start.hour, 12);
      expect(released.end.hour, 16);
      expect(released.title, 'DAY RELEASED BY OWNER');
      expect(released.source, AttributionSource.ownerDirective);
    },
  );

  test('owner coordination preserves historical events', () async {
    await repository.switchDemoUser(DemoFieldRepository.peterId);
    final planReadyId = repository.snapshot.events.single.id;
    await repository.switchDemoUser(DemoFieldRepository.stefanId);
    await repository.createOwnerDirective(
      workerId: DemoFieldRepository.peterId,
      date: DateTime(2026, 9, 13),
      type: DirectiveType.releaseAfterCurrentJob,
    );
    await repository.switchDemoUser(DemoFieldRepository.peterId);

    expect(
      repository.snapshot.events.any((event) => event.id == planReadyId),
      isTrue,
    );
    expect(
      repository.snapshot.events.first.type,
      FieldEventType.ownerDirectiveCreated,
    );
  });
}
