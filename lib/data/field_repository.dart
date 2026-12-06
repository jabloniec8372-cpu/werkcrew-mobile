import '../domain/field_models.dart';

/// Boundary between the field UI and its data source.
///
/// A future backend integration belongs in another implementation of this
/// interface. The widgets and controller must not define URLs, payloads,
/// authentication, planning rules, or other backend behavior.
abstract class FieldRepository {
  FieldSnapshot get snapshot;

  Future<void> switchDemoUser(String workerId);

  Future<void> markOnMyWay();

  Future<SickTodayReportResult> reportSickToday();

  Future<void> reportNeedToLeaveEarly({
    required DateTime leaveAt,
    required EarlyLeaveReason reason,
  });

  Future<void> submitException({
    required ExceptionReportType type,
    required String description,
  });

  Future<void> acknowledgeDirective(String directiveId);

  Future<void> createOwnerDirective({
    required String workerId,
    required DateTime date,
    required DirectiveType type,
    DateTime? scheduledFor,
    String note = '',
  });
}
