import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/field_repository.dart';
import '../domain/field_models.dart';

class FieldController extends ChangeNotifier {
  FieldController(this._repository) : _snapshot = _repository.snapshot {
    _scheduleProjectionRefresh();
  }

  final FieldRepository _repository;
  FieldSnapshot _snapshot;
  Timer? _projectionTimer;
  bool _sickTodaySending = false;
  SickTodayReportResult? _lastSickTodayResult;

  FieldSnapshot get snapshot => _snapshot;
  bool get sickTodaySending => _sickTodaySending;
  SickTodayReportResult? get lastSickTodayResult => _lastSickTodayResult;

  Future<void> switchDemoUser(String workerId) async {
    await _repository.switchDemoUser(workerId);
    _lastSickTodayResult = null;
    _refresh();
  }

  Future<void> markOnMyWay() async {
    await _repository.markOnMyWay();
    _refresh();
  }

  Future<SickTodayReportResult> reportSickToday() async {
    if (_sickTodaySending) {
      return const SickTodayReportResult(
        status: SickTodayReportStatus.rejected,
        message: 'The sick-today report is already being sent.',
        errorCode: 'CLIENT_REQUEST_IN_PROGRESS',
      );
    }
    _sickTodaySending = true;
    notifyListeners();
    try {
      final result = await _repository.reportSickToday();
      _lastSickTodayResult = result;
      _refresh();
      return result;
    } finally {
      _sickTodaySending = false;
      notifyListeners();
    }
  }

  Future<void> reportNeedToLeaveEarly({
    required DateTime leaveAt,
    required EarlyLeaveReason reason,
  }) async {
    await _repository.reportNeedToLeaveEarly(leaveAt: leaveAt, reason: reason);
    _refresh();
  }

  Future<void> submitException({
    required ExceptionReportType type,
    required String description,
  }) async {
    await _repository.submitException(type: type, description: description);
    _refresh();
  }

  Future<void> acknowledgeDirective([String? directiveId]) async {
    String? targetId = directiveId;
    if (targetId == null) {
      for (final directive in _snapshot.directives) {
        if (directive.status == DirectiveStatus.pending) {
          targetId = directive.id;
          break;
        }
      }
    }
    if (targetId == null) return;
    await _repository.acknowledgeDirective(targetId);
    _refresh();
  }

  Future<void> createOwnerDirective({
    required String workerId,
    required DateTime date,
    required DirectiveType type,
    DateTime? scheduledFor,
    String note = '',
  }) async {
    await _repository.createOwnerDirective(
      workerId: workerId,
      date: date,
      type: type,
      scheduledFor: scheduledFor,
      note: note,
    );
    _refresh();
  }

  void _refresh() {
    _snapshot = _repository.snapshot;
    notifyListeners();
    _scheduleProjectionRefresh();
  }

  void _scheduleProjectionRefresh() {
    _projectionTimer?.cancel();
    final changeAt = _snapshot.nextStateChangeAt;
    if (changeAt == null) return;
    final delay = changeAt.difference(_snapshot.generatedAt);
    if (delay <= Duration.zero) return;
    _projectionTimer = Timer(delay, _refresh);
  }

  @override
  void dispose() {
    _projectionTimer?.cancel();
    super.dispose();
  }
}
