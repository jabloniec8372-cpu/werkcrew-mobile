import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/field_models.dart';

abstract class UnavailableTodayReporter {
  Future<SickTodayReportResult> reportUnavailableToday(
    M2UnavailableTodayRequest request,
  );
}

class M2UnavailableTodayRequest {
  const M2UnavailableTodayRequest({
    required this.eventId,
    required this.actorId,
    required this.occurredAt,
    required this.planDayId,
  });

  final String eventId;
  final String actorId;
  final DateTime occurredAt;
  final String planDayId;

  Map<String, Object> toJson() => {
    'event_id': eventId,
    'schema_version': 1,
    'event_type': 'UNAVAILABLE_TODAY_REPORTED',
    'actor_id': actorId,
    'occurred_at': occurredAt.toUtc().toIso8601String(),
    'plan_day_id': planDayId,
    'reason_class': 'SICK',
    'offline_origin': false,
  };
}

class M2UnavailableTodayClient implements UnavailableTodayReporter {
  M2UnavailableTodayClient({
    required Uri baseUrl,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 8),
  }) : _baseUrl = baseUrl,
       _httpClient = httpClient ?? http.Client();

  final Uri _baseUrl;
  final http.Client _httpClient;
  final Duration timeout;

  Uri get endpoint =>
      _baseUrl.resolve('/api/m2/field-events/unavailable-today-reported');

  @override
  Future<SickTodayReportResult> reportUnavailableToday(
    M2UnavailableTodayRequest request,
  ) async {
    try {
      final response = await _httpClient
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json',
              // Existing controlled backend identity placeholder. This is not
              // represented as production authentication in MobileWC.
              'X-WERKcrew-Worker-ID': request.actorId,
            },
            body: jsonEncode(request.toJson()),
          )
          .timeout(timeout);
      return _interpret(response, request);
    } on TimeoutException {
      return const SickTodayReportResult(
        status: SickTodayReportStatus.timedOut,
        message: 'WERKcrew did not respond in time. Your availability has not changed. Retry sends the same event.',
        errorCode: 'CLIENT_TIMEOUT',
        retryable: true,
      );
    } on http.ClientException {
      return const SickTodayReportResult(
        status: SickTodayReportStatus.networkFailure,
        message: 'WERKcrew could not be reached. Your availability has not changed. Check the connection and retry.',
        errorCode: 'NETWORK_FAILURE',
        retryable: true,
      );
    } on FormatException {
      return const SickTodayReportResult(
        status: SickTodayReportStatus.invalidResponse,
        message: 'WERKcrew returned an invalid receipt. Your availability has not changed.',
        errorCode: 'INVALID_BACKEND_RESPONSE',
      );
    } catch (_) {
      return const SickTodayReportResult(
        status: SickTodayReportStatus.networkFailure,
        message: 'WERKcrew could not be reached. Your availability has not changed. Check the connection and retry.',
        errorCode: 'NETWORK_FAILURE',
        retryable: true,
      );
    }
  }

  SickTodayReportResult _interpret(
    http.Response response,
    M2UnavailableTodayRequest request,
  ) {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final body = _object(decoded, 'response');

    if (response.statusCode == 200) {
      final canonical = _M2UnavailableTodayResponse.fromJson(body);
      if (!canonical.isAuthoritativeSuccessFor(request)) {
        return SickTodayReportResult(
          status: SickTodayReportStatus.rejected,
          message: 'WERKcrew did not confirm this report. Your availability has not changed.',
          errorCode: canonical.reasonCodes.isEmpty
              ? 'M2_OUTCOME_${canonical.outcome}'
              : canonical.reasonCodes.join(','),
        );
      }
      final receipt = BackendFieldReceipt(
        eventId: canonical.eventId,
        serverEventId: canonical.serverEventId,
        outcome: canonical.outcome,
        replayed: canonical.replayed,
      );
      return SickTodayReportResult(
        status: SickTodayReportStatus.backendConfirmed,
        message: canonical.replayed
            ? 'WERKcrew confirmed the existing backend receipt.'
            : 'WERKcrew confirmed your sick-today report.',
        receipt: receipt,
      );
    }

    if (response.statusCode == 409 && body.containsKey('input_namespace')) {
      final canonical = _M2UnavailableTodayResponse.fromJson(body);
      return SickTodayReportResult(
        status: SickTodayReportStatus.rejected,
        message:
            'WERKcrew rejected this report. Your availability has not changed.',
        errorCode: canonical.reasonCodes.isEmpty
            ? 'M2_REJECTED'
            : canonical.reasonCodes.join(','),
      );
    }

    final error = _M2ErrorResponse.fromJson(body);
    if (response.statusCode == 503) {
      return SickTodayReportResult(
        status: SickTodayReportStatus.backendUnavailable,
        message: 'WERKcrew backend storage or canonical context is unavailable. Your availability has not changed.',
        errorCode: error.errorCode,
        retryable: error.retryable,
      );
    }
    if (response.statusCode == 409) {
      return SickTodayReportResult(
        status: SickTodayReportStatus.conflict,
        message: error.retryable
            ? 'WERKcrew detected a temporary state conflict. Your availability has not changed; retry uses the same event.'
            : 'WERKcrew detected an event conflict. Your availability has not changed.',
        errorCode: error.errorCode,
        retryable: error.retryable,
      );
    }
    return SickTodayReportResult(
      status: SickTodayReportStatus.rejected,
      message: 'WERKcrew did not accept this report. Your availability has not changed.',
      errorCode: error.errorCode,
      retryable: error.retryable,
    );
  }
}

class _M2UnavailableTodayResponse {
  const _M2UnavailableTodayResponse({
    required this.eventId,
    required this.serverEventId,
    required this.outcome,
    required this.replayed,
    required this.reasonCodes,
    required this.effects,
  });

  factory _M2UnavailableTodayResponse.fromJson(Map<String, Object?> json) {
    _exactKeys(json, const {
      'input_namespace',
      'event_id',
      'server_event_id',
      'processing_status',
      'outcome',
      'replayed',
      'missing_requirements',
      'reason_codes',
      'effects',
    }, 'canonical response');
    if (_string(json['input_namespace'], 'input_namespace') != 'FIELD_EVENT') {
      throw const FormatException('unexpected input_namespace');
    }
    if (_string(json['processing_status'], 'processing_status') !=
        'COMPLETED') {
      throw const FormatException('unexpected processing_status');
    }
    final serverEventId = _string(json['server_event_id'], 'server_event_id');
    if (!_uuidPattern.hasMatch(serverEventId)) {
      throw const FormatException('invalid server_event_id');
    }
    final effectsJson = _list(json['effects'], 'effects');
    return _M2UnavailableTodayResponse(
      eventId: _string(json['event_id'], 'event_id'),
      serverEventId: serverEventId,
      outcome: _string(json['outcome'], 'outcome'),
      replayed: _boolean(json['replayed'], 'replayed'),
      reasonCodes: _stringList(json['reason_codes'], 'reason_codes'),
      effects: effectsJson
          .map((item) => _M2PersistedEffect.fromJson(_object(item, 'effect')))
          .toList(growable: false),
    ).._validateMissingRequirements(json['missing_requirements']);
  }

  final String eventId;
  final String serverEventId;
  final String outcome;
  final bool replayed;
  final List<String> reasonCodes;
  final List<_M2PersistedEffect> effects;

  void _validateMissingRequirements(Object? value) {
    _stringList(value, 'missing_requirements');
  }

  bool isAuthoritativeSuccessFor(M2UnavailableTodayRequest request) {
    if (eventId != request.eventId || outcome != 'APPLIED') return false;
    return effects.any(
      (effect) =>
          effect.effectType == 'UNAVAILABLE_TODAY_RECORDED' &&
          effect.sourceId == request.eventId &&
          effect.planDayId == request.planDayId &&
          effect.actorId == request.actorId &&
          effect.reason == 'SICK',
    );
  }
}

class _M2PersistedEffect {
  const _M2PersistedEffect({
    required this.effectType,
    required this.sourceId,
    required this.planDayId,
    required this.actorId,
    required this.reason,
  });

  factory _M2PersistedEffect.fromJson(Map<String, Object?> json) {
    _exactKeys(json, const {
      'effect_type',
      'source_id',
      'plan_day_id',
      'job_id',
      'task_id',
      'assignment_id',
      'stage_id',
      'directive_id',
      'actor_id',
      'details',
      'outbox_status',
      'external_delivery',
    }, 'persisted effect');
    for (final field in const [
      'job_id',
      'task_id',
      'assignment_id',
      'stage_id',
      'directive_id',
    ]) {
      _nullableString(json[field], field);
    }
    if (_string(json['outbox_status'], 'outbox_status') != 'RECORDED' ||
        _string(json['external_delivery'], 'external_delivery') !=
            'NOT_IMPLEMENTED') {
      throw const FormatException('unexpected persisted effect status');
    }
    final details = _object(json['details'], 'details');
    for (final value in details.values) {
      if (value is! String) {
        throw const FormatException('effect details must contain strings');
      }
    }
    return _M2PersistedEffect(
      effectType: _string(json['effect_type'], 'effect_type'),
      sourceId: _string(json['source_id'], 'source_id'),
      planDayId: _nullableString(json['plan_day_id'], 'plan_day_id'),
      actorId: _nullableString(json['actor_id'], 'actor_id'),
      reason: details['reason'] as String?,
    );
  }

  final String effectType;
  final String sourceId;
  final String? planDayId;
  final String? actorId;
  final String? reason;
}

class _M2ErrorResponse {
  const _M2ErrorResponse({required this.errorCode, required this.retryable});

  factory _M2ErrorResponse.fromJson(Map<String, Object?> json) {
    _exactKeys(json, const {'detail'}, 'error response');
    final detail = _object(json['detail'], 'detail');
    if (!detail.containsKey('error_code')) {
      throw const FormatException('missing error_code');
    }
    final retryable = detail['retryable'];
    return _M2ErrorResponse(
      errorCode: _string(detail['error_code'], 'error_code'),
      retryable: retryable == null ? false : _boolean(retryable, 'retryable'),
    );
  }

  final String errorCode;
  final bool retryable;
}

final _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
);

Map<String, Object?> _object(Object? value, String field) {
  if (value is! Map) throw FormatException('$field must be an object');
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String) {
      throw FormatException('$field keys must be strings');
    }
    result[entry.key as String] = entry.value;
  }
  return result;
}

List<Object?> _list(Object? value, String field) {
  if (value is! List) throw FormatException('$field must be a list');
  return value.cast<Object?>();
}

List<String> _stringList(Object? value, String field) {
  final items = _list(value, field);
  if (items.any((item) => item is! String)) {
    throw FormatException('$field must contain strings');
  }
  return items.cast<String>();
}

String _string(Object? value, String field) {
  if (value is! String || value.isEmpty) {
    throw FormatException('$field must be a non-empty string');
  }
  return value;
}

String? _nullableString(Object? value, String field) {
  if (value == null) return null;
  return _string(value, field);
}

bool _boolean(Object? value, String field) {
  if (value is! bool) throw FormatException('$field must be a boolean');
  return value;
}

void _exactKeys(
  Map<String, Object?> value,
  Set<String> expected,
  String field,
) {
  final actual = value.keys.toSet();
  if (actual.length != expected.length ||
      !actual.containsAll(expected) ||
      !expected.containsAll(actual)) {
    throw FormatException('$field has unexpected fields');
  }
}
