import 'package:uuid/uuid.dart';

import '../domain/field_models.dart';
import 'field_repository.dart';
import 'm2_unavailable_today_client.dart';

class DemoFieldRepository implements FieldRepository {
  DemoFieldRepository({
    DateTime Function()? now,
    UnavailableTodayReporter? sickTodayReporter,
    Map<String, String> canonicalPlanDayIds = const {},
    String Function()? eventIdFactory,
  }) : _now = now ?? DateTime.now,
       _sickTodayReporter = sickTodayReporter,
       _canonicalPlanDayIds = Map.unmodifiable(canonicalPlanDayIds),
       _eventIdFactory = eventIdFactory ?? const Uuid().v4 {
    final current = _now();
    final today = _dateOnly(current);

    _workers = {
      annaId: const WorkerProfile(
        id: annaId,
        name: 'Anna Fischer',
        role: UserRole.worker,
        availability: WorkerAvailability.available,
      ),
      stefanId: const WorkerProfile(
        id: stefanId,
        name: 'Stefan Müller',
        role: UserRole.owner,
        availability: WorkerAvailability.available,
      ),
      peterId: const WorkerProfile(
        id: peterId,
        name: 'Peter Berger',
        role: UserRole.worker,
        availability: WorkerAvailability.available,
      ),
    };

    _plans = {
      annaId: const DayPlan(
        workerId: annaId,
        project: 'Bathroom renovation',
        location: 'Berlin',
        task: 'Waterproofing',
        plannedTime: '07:00–15:00',
        vehicle: 'Company vehicle',
        status: DayPlanStatus.ready,
      ),
      stefanId: const DayPlan(
        workerId: stefanId,
        project: 'Workshop coordination',
        location: 'Berlin',
        task: 'Site walk and supplier check',
        plannedTime: '08:00–16:00',
        vehicle: 'Company vehicle',
        status: DayPlanStatus.ready,
      ),
      peterId: const DayPlan(
        workerId: peterId,
        project: 'Heating retrofit',
        location: 'Potsdam',
        task: 'Pipe installation',
        plannedTime: '07:00–12:00',
        vehicle: 'Company vehicle',
        status: DayPlanStatus.ready,
      ),
    };

    _calendarEntries = _seedCalendar(today);
    _directives = [
      WorkerDirective(
        id: 'directive-001',
        workerId: annaId,
        type: DirectiveType.updatedPlan,
        title: 'UPDATED PLAN RECEIVED',
        message:
            'Your assignment has changed.\nPlease review the updated plan.',
        source: AttributionSource.werkcrewDemoSeed,
        createdByName: 'WERKcrew demo seed',
        createdAt: DateTime(today.year, today.month, today.day, 6, 35),
        status: DirectiveStatus.pending,
        previousTask: 'Bathroom waterproofing',
        updatedInstruction: 'Review updated assignment before departure',
      ),
    ];
    _events = [
      for (final worker in _workers.values)
        FieldEvent(
          id: 'demo-${_nextEventId++}',
          workerId: worker.id,
          type: FieldEventType.planReady,
          title: "Today's plan ready",
          detail: '${_plans[worker.id]!.project} · ${_plans[worker.id]!.task}',
          source: AttributionSource.werkcrewDemoSeed,
          occurredAt: DateTime(today.year, today.month, today.day, 6, 40),
        ),
    ];
  }

  static const annaId = 'anna-fischer';
  static const stefanId = 'stefan-muller';
  static const peterId = 'peter-berger';

  final DateTime Function() _now;
  final UnavailableTodayReporter? _sickTodayReporter;
  final Map<String, String> _canonicalPlanDayIds;
  final String Function() _eventIdFactory;
  String _activeUserId = annaId;
  int _nextEventId = 1;
  int _nextDirectiveId = 1;
  int _nextLeaveId = 1;

  late final Map<String, WorkerProfile> _workers;
  late final Map<String, DayPlan> _plans;
  late List<CalendarEntry> _calendarEntries;
  late List<WorkerDirective> _directives;
  late List<FieldEvent> _events;
  final List<EarlyLeaveChange> _earlyLeaveChanges = [];
  final Map<String, M2UnavailableTodayRequest> _pendingSickRequests = {};
  final Map<String, BackendFieldReceipt> _backendReceipts = {};

  @override
  FieldSnapshot get snapshot {
    final current = _now();
    final baseWorker = _workers[_activeUserId]!;
    final projectedWorker = baseWorker.copyWith(
      availability: _projectAvailability(baseWorker, current),
    );
    final projectedPlan = _projectPlan(
      _plans[_activeUserId]!,
      projectedWorker.availability,
    );

    final userDirectives =
        _directives
            .where((directive) => directive.workerId == _activeUserId)
            .toList()
          ..sort(_compareDirectives);
    final userEvents = _events
        .where((event) => event.workerId == _activeUserId)
        .toList()
        .reversed
        .toList();
    final myEntries =
        _calendarEntries
            .where((entry) => entry.workerId == _activeUserId)
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    final companyEntries = baseWorker.role == UserRole.owner
        ? (_calendarEntries.toList()
            ..sort((a, b) => a.start.compareTo(b.start)))
        : <CalendarEntry>[];

    return FieldSnapshot(
      generatedAt: current,
      worker: projectedWorker,
      plan: projectedPlan,
      demoUsers: _workers.values.toList(),
      directives: userDirectives,
      events: userEvents,
      myCalendarEntries: myEntries,
      companyCalendarEntries: companyEntries,
      earlyLeaveChange: _earlyLeaveFor(_activeUserId, current),
      nextStateChangeAt: _nextStateChangeFor(_activeUserId, current),
      sickTodayBackendConnected:
          _sickTodayReporter != null &&
          _canonicalPlanDayIds.containsKey(_activeUserId),
      latestBackendReceipt: _backendReceipts[_activeUserId],
    );
  }

  @override
  Future<void> switchDemoUser(String workerId) async {
    if (_workers.containsKey(workerId)) _activeUserId = workerId;
  }

  @override
  Future<void> markOnMyWay() async {
    final currentWorker = snapshot.worker;
    final plan = _plans[_activeUserId]!;
    if (currentWorker.availability != WorkerAvailability.available ||
        plan.status != DayPlanStatus.ready) {
      return;
    }
    _plans[_activeUserId] = plan.copyWith(status: DayPlanStatus.onMyWay);
    _addEvent(
      workerId: _activeUserId,
      type: FieldEventType.onMyWay,
      title: 'On my way',
      detail: 'Departure status recorded locally',
      source: AttributionSource.workerReported,
    );
  }

  @override
  Future<SickTodayReportResult> reportSickToday() async {
    final worker = _workers[_activeUserId]!;
    if (worker.availability == WorkerAvailability.unavailableToday) {
      final receipt = _backendReceipts[_activeUserId];
      return SickTodayReportResult(
        status: receipt == null
            ? SickTodayReportStatus.localDemoConfirmed
            : SickTodayReportStatus.backendConfirmed,
        message: receipt == null
            ? 'Sick-today report is already stored in local demo state.'
            : 'WERKcrew already confirmed this sick-today report.',
        receipt: receipt,
      );
    }

    final reporter = _sickTodayReporter;
    if (reporter == null) {
      _applySickTodayConfirmation(
        source: AttributionSource.workerReported,
        title: 'Sick today reported',
        detail: 'Availability set to unavailable today',
      );
      return const SickTodayReportResult(
        status: SickTodayReportStatus.localDemoConfirmed,
        message: 'Sick report saved to local demo data.',
      );
    }

    final planDayId = _canonicalPlanDayIds[_activeUserId];
    if (planDayId == null) {
      return const SickTodayReportResult(
        status: SickTodayReportStatus.rejected,
        message: 'Real sick-today reporting is connected only for the Anna demo fixture. Your availability has not changed.',
        errorCode: 'DEMO_FIXTURE_NOT_CONNECTED',
      );
    }

    final request = _pendingSickRequests.putIfAbsent(
      _activeUserId,
      () => M2UnavailableTodayRequest(
        eventId: _eventIdFactory(),
        actorId: _activeUserId,
        occurredAt: _now(),
        planDayId: planDayId,
      ),
    );
    final result = await reporter.reportUnavailableToday(request);
    if (!result.isBackendConfirmed) return result;

    final receipt = result.receipt!;
    _backendReceipts[_activeUserId] = receipt;
    _applySickTodayConfirmation(
      source: AttributionSource.backendConfirmed,
      title: 'Sick today confirmed by WERKcrew',
      detail:
          'Canonical M2 receipt · ${receipt.outcome} · ${receipt.replayed ? 'Replay' : 'Original'}',
      receipt: receipt,
    );
    return result;
  }

  void _applySickTodayConfirmation({
    required AttributionSource source,
    required String title,
    required String detail,
    BackendFieldReceipt? receipt,
  }) {
    final worker = _workers[_activeUserId]!;
    _workers[_activeUserId] = worker.copyWith(
      availability: WorkerAvailability.unavailableToday,
    );
    _plans[_activeUserId] = _plans[_activeUserId]!.copyWith(
      status: DayPlanStatus.pausedAwaitingWerkcrewUpdate,
    );
    _directives = [
      for (final directive in _directives)
        if (directive.workerId == _activeUserId &&
            directive.status == DirectiveStatus.pending)
          directive.copyWith(status: DirectiveStatus.inactiveForAvailability)
        else
          directive,
    ];
    _addEvent(
      workerId: _activeUserId,
      type: FieldEventType.sickToday,
      title: title,
      detail: detail,
      source: source,
      backendReceipt: receipt,
    );
  }

  @override
  Future<void> reportNeedToLeaveEarly({
    required DateTime leaveAt,
    required EarlyLeaveReason reason,
  }) async {
    final current = _now();
    if (!_isSameDate(current, leaveAt)) return;

    final change = EarlyLeaveChange(
      id: 'leave-${_nextLeaveId++}',
      workerId: _activeUserId,
      effectiveAt: leaveAt,
      reason: reason,
      source: AttributionSource.workerReported,
      reportedAt: current,
    );
    _earlyLeaveChanges.add(change);
    _calendarEntries.add(
      CalendarEntry(
        id: 'calendar-${change.id}',
        workerId: _activeUserId,
        start: leaveAt,
        end: DateTime(leaveAt.year, leaveAt.month, leaveAt.day + 1),
        title: 'UNAVAILABLE AFTER ${_formatTime(leaveAt)}',
        subtitle: 'Need to leave early',
        type: CalendarEntryType.leaveEarly,
        source: AttributionSource.workerReported,
        sourceDetail: 'Worker reported · Demo/local state',
      ),
    );
    _addEvent(
      workerId: _activeUserId,
      type: FieldEventType.earlyLeaveReported,
      title: 'Need to leave early received',
      detail: 'Leave at ${_formatTime(leaveAt)} · ${_reasonLabel(reason)}',
      source: AttributionSource.workerReported,
    );
  }

  @override
  Future<void> submitException({
    required ExceptionReportType type,
    required String description,
  }) async {
    final (eventType, title) = switch (type) {
      ExceptionReportType.problem => (
        FieldEventType.problem,
        'Problem reported',
      ),
      ExceptionReportType.siteCondition => (
        FieldEventType.siteCondition,
        'Site condition reported',
      ),
      ExceptionReportType.note => (FieldEventType.note, 'Note added'),
    };
    _addEvent(
      workerId: _activeUserId,
      type: eventType,
      title: title,
      detail: description,
      source: AttributionSource.workerReported,
    );
  }

  @override
  Future<void> createOwnerDirective({
    required String workerId,
    required DateTime date,
    required DirectiveType type,
    DateTime? scheduledFor,
    String note = '',
  }) async {
    final owner = _workers[_activeUserId]!;
    if (owner.role != UserRole.owner || !_workers.containsKey(workerId)) return;
    if (type == DirectiveType.updatedPlan) return;
    if (type == DirectiveType.beAtBase && scheduledFor == null) return;

    final trimmedNote = note.trim();
    if (type == DirectiveType.callCustomer && trimmedNote.isEmpty) return;
    final message = switch (type) {
      DirectiveType.beAtBase =>
        'Be at the base at ${_formatTime(scheduledFor!)}.'
            '${trimmedNote.isEmpty ? '' : '\n$trimmedNote'}',
      DirectiveType.releaseAfterCurrentJob => 'Finish your current assignment. Your remaining availability today has been released by the owner.',
      DirectiveType.callCustomer =>
        'Call the customer.'
            '${trimmedNote.isEmpty ? '' : '\n$trimmedNote'}',
      DirectiveType.updatedPlan => '',
    };
    final now = _now();
    final directive = WorkerDirective(
      id: 'owner-directive-${_nextDirectiveId++}',
      workerId: workerId,
      type: type,
      title: 'OWNER REQUEST',
      message: message,
      source: AttributionSource.ownerDirective,
      createdByName: owner.name,
      createdAt: now,
      status: DirectiveStatus.pending,
      scheduledFor: scheduledFor,
    );
    _directives.add(directive);

    if (type == DirectiveType.releaseAfterCurrentJob) {
      _calendarEntries = [
        for (final entry in _calendarEntries)
          if (entry.workerId == workerId &&
              _isSameDate(entry.start, date) &&
              entry.type == CalendarEntryType.available)
            entry.copyWith(
              title: 'DAY RELEASED BY OWNER',
              subtitle: 'Not available for reassignment',
              type: CalendarEntryType.ownerReleased,
              source: AttributionSource.ownerDirective,
              sourceDetail: 'Owner directive · ${owner.name}',
            )
          else
            entry,
      ];
    }

    _addEvent(
      workerId: workerId,
      type: FieldEventType.ownerDirectiveCreated,
      title: _directiveEventTitle(type),
      detail: 'Owner directive · ${owner.name}',
      source: AttributionSource.ownerDirective,
    );
  }

  @override
  Future<void> acknowledgeDirective(String directiveId) async {
    final index = _directives.indexWhere(
      (directive) =>
          directive.id == directiveId &&
          directive.workerId == _activeUserId &&
          directive.status == DirectiveStatus.pending,
    );
    if (index == -1) return;

    final directive = _directives[index];
    _directives[index] = directive.copyWith(
      status: DirectiveStatus.acknowledged,
    );
    _addEvent(
      workerId: _activeUserId,
      type: FieldEventType.directiveAcknowledged,
      title: directive.type == DirectiveType.updatedPlan
          ? 'Updated plan acknowledged'
          : 'Owner directive acknowledged',
      detail: 'Delivery acknowledged: I received this directive. Not approval.',
      source: AttributionSource.workerReported,
    );
  }

  WorkerAvailability _projectAvailability(
    WorkerProfile worker,
    DateTime current,
  ) {
    if (worker.availability == WorkerAvailability.unavailableToday) {
      return WorkerAvailability.unavailableToday;
    }

    final earlyLeave = _earlyLeaveFor(worker.id, current);
    if (earlyLeave != null && !current.isBefore(earlyLeave.effectiveAt)) {
      return WorkerAvailability.unavailableRemainderOfToday;
    }

    for (final entry in _calendarEntries) {
      if (entry.workerId == worker.id &&
          entry.type == CalendarEntryType.ownerReleased &&
          _isSameDate(entry.start, current) &&
          !current.isBefore(entry.start) &&
          current.isBefore(entry.end)) {
        return WorkerAvailability.ownerReleasedToday;
      }
    }
    return WorkerAvailability.available;
  }

  DayPlan _projectPlan(DayPlan plan, WorkerAvailability availability) {
    return switch (availability) {
      WorkerAvailability.unavailableToday ||
      WorkerAvailability.unavailableRemainderOfToday => plan.copyWith(
        status: DayPlanStatus.pausedAwaitingWerkcrewUpdate,
      ),
      WorkerAvailability.ownerReleasedToday => plan.copyWith(
        status: DayPlanStatus.ownerReleased,
      ),
      WorkerAvailability.available => plan,
    };
  }

  EarlyLeaveChange? _earlyLeaveFor(String workerId, DateTime current) {
    final matching =
        _earlyLeaveChanges
            .where(
              (change) =>
                  change.workerId == workerId &&
                  _isSameDate(change.effectiveAt, current),
            )
            .toList()
          ..sort((a, b) => b.reportedAt.compareTo(a.reportedAt));
    return matching.isEmpty ? null : matching.first;
  }

  DateTime? _nextStateChangeFor(String workerId, DateTime current) {
    final candidates = <DateTime>[];
    final leave = _earlyLeaveFor(workerId, current);
    if (leave != null && leave.effectiveAt.isAfter(current)) {
      candidates.add(leave.effectiveAt);
    }
    candidates.addAll(
      _calendarEntries
          .where(
            (entry) =>
                entry.workerId == workerId &&
                entry.type == CalendarEntryType.ownerReleased &&
                _isSameDate(entry.start, current) &&
                entry.start.isAfter(current),
          )
          .map((entry) => entry.start),
    );
    candidates.sort();
    return candidates.isEmpty ? null : candidates.first;
  }

  void _addEvent({
    required String workerId,
    required FieldEventType type,
    required String title,
    required String detail,
    required AttributionSource source,
    BackendFieldReceipt? backendReceipt,
  }) {
    _events.add(
      FieldEvent(
        id: 'demo-${_nextEventId++}',
        workerId: workerId,
        type: type,
        title: title,
        detail: detail,
        source: source,
        occurredAt: _now(),
        backendReceipt: backendReceipt,
      ),
    );
  }

  static int _compareDirectives(WorkerDirective a, WorkerDirective b) {
    final aPending = a.status == DirectiveStatus.pending ? 0 : 1;
    final bPending = b.status == DirectiveStatus.pending ? 0 : 1;
    if (aPending != bPending) return aPending.compareTo(bPending);
    return b.createdAt.compareTo(a.createdAt);
  }

  static List<CalendarEntry> _seedCalendar(DateTime today) {
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final entries = <CalendarEntry>[];
    const annaWork = [
      'Bathroom renovation',
      'Kitchen refurbishment',
      'Bathroom renovation',
      'Apartment fit-out',
      'Bathroom renovation',
      'Maintenance support',
      'Bathroom renovation',
    ];

    for (var day = 0; day < 7; day++) {
      final date = weekStart.add(Duration(days: day));
      entries.addAll([
        CalendarEntry(
          id: 'anna-$day',
          workerId: annaId,
          start: _atTime(date, 7),
          end: _atTime(date, 15),
          title: annaWork[day],
          subtitle: day == today.weekday - 1
              ? 'Waterproofing · Berlin'
              : 'Assigned work · Berlin',
          type: CalendarEntryType.assignment,
          source: AttributionSource.werkcrewDemoSeed,
          sourceDetail: 'Added by WERKcrew · Demo seed',
        ),
        CalendarEntry(
          id: 'peter-job-$day',
          workerId: peterId,
          start: _atTime(date, 7),
          end: _atTime(date, 12),
          title: 'Job A · Heating retrofit',
          subtitle: 'Pipe installation · Potsdam',
          type: CalendarEntryType.assignment,
          source: AttributionSource.werkcrewDemoSeed,
          sourceDetail: 'Added by WERKcrew · Demo seed',
        ),
        CalendarEntry(
          id: 'peter-available-$day',
          workerId: peterId,
          start: _atTime(date, 12),
          end: _atTime(date, 16),
          title: 'AVAILABLE',
          subtitle: 'Remaining work availability',
          type: CalendarEntryType.available,
          source: AttributionSource.demoLocalState,
          sourceDetail: 'Demo/local state',
        ),
        CalendarEntry(
          id: 'stefan-$day',
          workerId: stefanId,
          start: _atTime(date, 8),
          end: _atTime(date, 16),
          title: 'Workshop coordination',
          subtitle: 'Owner field work · Berlin',
          type: CalendarEntryType.assignment,
          source: AttributionSource.werkcrewDemoSeed,
          sourceDetail: 'Added by WERKcrew · Demo seed',
        ),
      ]);
    }
    return entries;
  }

  static DateTime _atTime(DateTime date, int hour, [int minute = 0]) {
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  static DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  static bool _isSameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String _formatTime(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  static String _reasonLabel(EarlyLeaveReason reason) => switch (reason) {
    EarlyLeaveReason.personal => 'Personal',
    EarlyLeaveReason.familyEmergency => 'Family emergency',
  };

  static String _directiveEventTitle(DirectiveType type) => switch (type) {
    DirectiveType.beAtBase => 'Be at base directive created',
    DirectiveType.releaseAfterCurrentJob =>
      'Release after current job directive created',
    DirectiveType.callCustomer => 'Call customer directive created',
    DirectiveType.updatedPlan => 'Updated plan directive created',
  };
}
