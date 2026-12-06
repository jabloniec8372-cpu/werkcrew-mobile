enum UserRole { worker, owner }

enum WorkerAvailability {
  available,
  unavailableToday,
  unavailableRemainderOfToday,
  ownerReleasedToday,
}

enum DayPlanStatus {
  ready,
  onMyWay,
  pausedAwaitingWerkcrewUpdate,
  ownerReleased,
}

enum DirectiveStatus { pending, acknowledged, inactiveForAvailability }

enum DirectiveType {
  updatedPlan,
  beAtBase,
  releaseAfterCurrentJob,
  callCustomer,
}

enum AttributionSource {
  workerReported,
  ownerDirective,
  werkcrewDemoSeed,
  demoLocalState,
  backendConfirmed,
}

enum CalendarEntryType { assignment, available, leaveEarly, ownerReleased }

enum EarlyLeaveReason { personal, familyEmergency }

enum FieldEventType {
  planReady,
  onMyWay,
  sickToday,
  problem,
  siteCondition,
  note,
  earlyLeaveReported,
  ownerDirectiveCreated,
  directiveAcknowledged,
}

enum ExceptionReportType { problem, siteCondition, note }

enum SickTodayReportStatus {
  backendConfirmed,
  localDemoConfirmed,
  rejected,
  conflict,
  timedOut,
  networkFailure,
  backendUnavailable,
  invalidResponse,
}

class BackendFieldReceipt {
  const BackendFieldReceipt({
    required this.eventId,
    required this.serverEventId,
    required this.outcome,
    required this.replayed,
  });

  final String eventId;
  final String serverEventId;
  final String outcome;
  final bool replayed;
}

class SickTodayReportResult {
  const SickTodayReportResult({
    required this.status,
    required this.message,
    this.errorCode,
    this.retryable = false,
    this.receipt,
  });

  final SickTodayReportStatus status;
  final String message;
  final String? errorCode;
  final bool retryable;
  final BackendFieldReceipt? receipt;

  bool get isBackendConfirmed =>
      status == SickTodayReportStatus.backendConfirmed && receipt != null;

  bool get isConfirmed =>
      isBackendConfirmed || status == SickTodayReportStatus.localDemoConfirmed;
}

class WorkerProfile {
  const WorkerProfile({
    required this.id,
    required this.name,
    required this.role,
    required this.availability,
  });

  final String id;
  final String name;
  final UserRole role;
  final WorkerAvailability availability;

  WorkerProfile copyWith({WorkerAvailability? availability}) {
    return WorkerProfile(
      id: id,
      name: name,
      role: role,
      availability: availability ?? this.availability,
    );
  }
}

class DayPlan {
  const DayPlan({
    required this.workerId,
    required this.project,
    required this.location,
    required this.task,
    required this.plannedTime,
    required this.vehicle,
    required this.status,
  });

  final String workerId;
  final String project;
  final String location;
  final String task;
  final String plannedTime;
  final String vehicle;
  final DayPlanStatus status;

  DayPlan copyWith({DayPlanStatus? status}) {
    return DayPlan(
      workerId: workerId,
      project: project,
      location: location,
      task: task,
      plannedTime: plannedTime,
      vehicle: vehicle,
      status: status ?? this.status,
    );
  }
}

class FieldEvent {
  const FieldEvent({
    required this.id,
    required this.workerId,
    required this.type,
    required this.title,
    required this.detail,
    required this.source,
    required this.occurredAt,
    this.backendReceipt,
  });

  final String id;
  final String workerId;
  final FieldEventType type;
  final String title;
  final String detail;
  final AttributionSource source;
  final DateTime occurredAt;
  final BackendFieldReceipt? backendReceipt;
}

class WorkerDirective {
  const WorkerDirective({
    required this.id,
    required this.workerId,
    required this.type,
    required this.title,
    required this.message,
    required this.source,
    required this.createdByName,
    required this.createdAt,
    required this.status,
    this.scheduledFor,
    this.previousTask,
    this.updatedInstruction,
  });

  final String id;
  final String workerId;
  final DirectiveType type;
  final String title;
  final String message;
  final AttributionSource source;
  final String createdByName;
  final DateTime createdAt;
  final DirectiveStatus status;
  final DateTime? scheduledFor;
  final String? previousTask;
  final String? updatedInstruction;

  WorkerDirective copyWith({DirectiveStatus? status}) {
    return WorkerDirective(
      id: id,
      workerId: workerId,
      type: type,
      title: title,
      message: message,
      source: source,
      createdByName: createdByName,
      createdAt: createdAt,
      status: status ?? this.status,
      scheduledFor: scheduledFor,
      previousTask: previousTask,
      updatedInstruction: updatedInstruction,
    );
  }
}

class CalendarEntry {
  const CalendarEntry({
    required this.id,
    required this.workerId,
    required this.start,
    required this.end,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.source,
    required this.sourceDetail,
  });

  final String id;
  final String workerId;
  final DateTime start;
  final DateTime end;
  final String title;
  final String subtitle;
  final CalendarEntryType type;
  final AttributionSource source;
  final String sourceDetail;

  CalendarEntry copyWith({
    String? title,
    String? subtitle,
    CalendarEntryType? type,
    AttributionSource? source,
    String? sourceDetail,
  }) {
    return CalendarEntry(
      id: id,
      workerId: workerId,
      start: start,
      end: end,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      type: type ?? this.type,
      source: source ?? this.source,
      sourceDetail: sourceDetail ?? this.sourceDetail,
    );
  }
}

class EarlyLeaveChange {
  const EarlyLeaveChange({
    required this.id,
    required this.workerId,
    required this.effectiveAt,
    required this.reason,
    required this.source,
    required this.reportedAt,
  });

  final String id;
  final String workerId;
  final DateTime effectiveAt;
  final EarlyLeaveReason reason;
  final AttributionSource source;
  final DateTime reportedAt;
}

class FieldSnapshot {
  FieldSnapshot({
    required this.generatedAt,
    required this.worker,
    required this.plan,
    required List<WorkerProfile> demoUsers,
    required List<WorkerDirective> directives,
    required List<FieldEvent> events,
    required List<CalendarEntry> myCalendarEntries,
    required List<CalendarEntry> companyCalendarEntries,
    required this.earlyLeaveChange,
    required this.nextStateChangeAt,
    required this.sickTodayBackendConnected,
    required this.latestBackendReceipt,
  }) : demoUsers = List.unmodifiable(demoUsers),
       directives = List.unmodifiable(directives),
       events = List.unmodifiable(events),
       myCalendarEntries = List.unmodifiable(myCalendarEntries),
       companyCalendarEntries = List.unmodifiable(companyCalendarEntries);

  final DateTime generatedAt;
  final WorkerProfile worker;
  final DayPlan plan;
  final List<WorkerProfile> demoUsers;
  final List<WorkerDirective> directives;
  final List<FieldEvent> events;
  final List<CalendarEntry> myCalendarEntries;
  final List<CalendarEntry> companyCalendarEntries;
  final EarlyLeaveChange? earlyLeaveChange;
  final DateTime? nextStateChangeAt;
  final bool sickTodayBackendConnected;
  final BackendFieldReceipt? latestBackendReceipt;

  bool get canViewCompanyCalendar => worker.role == UserRole.owner;

  /// Compatibility accessor for the seeded v0.1 directive.
  WorkerDirective get directive => directives.first;
}
