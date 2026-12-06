import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:werkcrew_mobilewc/data/demo_fixture.dart';
import 'package:werkcrew_mobilewc/data/demo_field_repository.dart';
import 'package:werkcrew_mobilewc/data/m2_unavailable_today_client.dart';
import 'package:werkcrew_mobilewc/domain/field_models.dart';

const _eventId = '018f6f3e-7c45-7ac8-b0b6-6f1f93194c21';
const _serverEventId = '6a166438-239d-4b0a-8277-d613db328547';

void main() {
  group('canonical M2 unavailable-today adapter', () {
    test('accepts exact APPLIED response as backend confirmation', () async {
      final client = _clientWith((request) async {
        expect(
          request.url.path,
          '/api/m2/field-events/unavailable-today-reported',
        );
        expect(
          request.headers['X-WERKcrew-Worker-ID'],
          DemoFixture.workerId,
        );
        final sent = jsonDecode(request.body) as Map<String, dynamic>;
        expect(sent, {
          'event_id': _eventId,
          'schema_version': 1,
          'event_type': 'UNAVAILABLE_TODAY_REPORTED',
          'actor_id': DemoFixture.workerId,
          'occurred_at': '2026-09-14T06:05:00.000Z',
          'plan_day_id': DemoFixture.planDayId,
          'reason_class': 'SICK',
          'offline_origin': false,
        });
        return http.Response(
          jsonEncode(_successResponse(sent)),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final result = await client.reportUnavailableToday(_request());

      expect(result.status, SickTodayReportStatus.backendConfirmed);
      expect(result.receipt?.outcome, 'APPLIED');
      expect(result.receipt?.replayed, isFalse);
      expect(result.receipt?.serverEventId, _serverEventId);
    });

    test('accepts valid APPLIED replay as backend confirmation', () async {
      final client = _clientWith((request) async {
        final sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode(_successResponse(sent, replayed: true)),
          200,
        );
      });

      final result = await client.reportUnavailableToday(_request());

      expect(result.status, SickTodayReportStatus.backendConfirmed);
      expect(result.receipt?.replayed, isTrue);
      expect(result.message, contains('existing backend receipt'));
    });

    test('completed backend rejection cannot produce success', () async {
      final client = _clientWith((request) async {
        final sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            ..._successResponse(sent),
            'outcome': 'REJECTED',
            'reason_codes': ['PLAN_DAY_ACTOR_MISMATCH'],
            'effects': <Object>[],
          }),
          409,
        );
      });

      final result = await client.reportUnavailableToday(_request());

      expect(result.status, SickTodayReportStatus.rejected);
      expect(result.errorCode, 'PLAN_DAY_ACTOR_MISMATCH');
      expect(result.receipt, isNull);
    });

    test('durable input conflict is represented truthfully', () async {
      final client = _clientWith(
        (_) async => http.Response(
          jsonEncode(
            _errorResponse(
              'M2_INPUT_CONFLICT',
              processingStatus: 'CONFLICT_RECORDED',
            ),
          ),
          409,
        ),
      );

      final result = await client.reportUnavailableToday(_request());

      expect(result.status, SickTodayReportStatus.conflict);
      expect(result.errorCode, 'M2_INPUT_CONFLICT');
      expect(result.isConfirmed, isFalse);
    });

    test('timeout and network failures remain retryable failures', () async {
      final neverCompletes = Completer<http.Response>();
      final timeoutClient = _clientWith(
        (_) => neverCompletes.future,
        timeout: const Duration(milliseconds: 5),
      );
      final networkClient = _clientWith(
        (_) async => throw http.ClientException('offline'),
      );

      final timedOut = await timeoutClient.reportUnavailableToday(_request());
      final network = await networkClient.reportUnavailableToday(_request());

      expect(timedOut.status, SickTodayReportStatus.timedOut);
      expect(timedOut.retryable, isTrue);
      expect(network.status, SickTodayReportStatus.networkFailure);
      expect(network.retryable, isTrue);
    });

    test('canonical storage unavailable cannot produce success', () async {
      final client = _clientWith(
        (_) async => http.Response(
          jsonEncode(
            _errorResponse(
              'CANONICAL_STORAGE_UNAVAILABLE',
              processingStatus: 'NOT_COMPLETED',
            ),
          ),
          503,
        ),
      );

      final result = await client.reportUnavailableToday(_request());

      expect(result.status, SickTodayReportStatus.backendUnavailable);
      expect(result.errorCode, 'CANONICAL_STORAGE_UNAVAILABLE');
      expect(result.receipt, isNull);
    });

    test('invalid APPLIED response cannot produce a receipt', () async {
      final client = _clientWith((request) async {
        final sent = jsonDecode(request.body) as Map<String, dynamic>;
        final response = _successResponse(sent);
        response['unexpected'] = true;
        return http.Response(jsonEncode(response), 200);
      });

      final result = await client.reportUnavailableToday(_request());

      expect(result.status, SickTodayReportStatus.invalidResponse);
      expect(result.receipt, isNull);
    });
  });

  group('repository authority and retry behavior', () {
    test('stable event UUID and timestamp are retained across retry', () async {
      final sentBodies = <Map<String, dynamic>>[];
      var attempts = 0;
      var generatedIds = 0;
      final client = _clientWith((request) async {
        final sent = jsonDecode(request.body) as Map<String, dynamic>;
        sentBodies.add(sent);
        attempts++;
        if (attempts == 1) throw http.ClientException('offline');
        return http.Response(jsonEncode(_successResponse(sent)), 200);
      });
      final repository = _connectedRepository(
        client,
        eventIdFactory: () {
          generatedIds++;
          return _eventId;
        },
      );

      final first = await repository.reportSickToday();
      expect(first.status, SickTodayReportStatus.networkFailure);
      expect(
        repository.snapshot.worker.availability,
        WorkerAvailability.available,
      );

      final retry = await repository.reportSickToday();

      expect(retry.status, SickTodayReportStatus.backendConfirmed);
      expect(generatedIds, 1);
      expect(sentBodies, hasLength(2));
      expect(sentBodies[1]['event_id'], sentBodies[0]['event_id']);
      expect(sentBodies[1]['occurred_at'], sentBodies[0]['occurred_at']);
      expect(
        repository.snapshot.worker.availability,
        WorkerAvailability.unavailableToday,
      );
    });

    test('no optimistic local success while request is pending', () async {
      final reporter = _CompletingReporter();
      final repository = _connectedRepository(reporter);

      final pending = repository.reportSickToday();

      expect(reporter.request, isNotNull);
      expect(
        repository.snapshot.worker.availability,
        WorkerAvailability.available,
      );
      expect(repository.snapshot.latestBackendReceipt, isNull);

      reporter.complete(_confirmedResult(reporter.request!.eventId));
      await pending;
      expect(
        repository.snapshot.worker.availability,
        WorkerAvailability.unavailableToday,
      );
      expect(repository.snapshot.latestBackendReceipt, isNotNull);
      expect(
        repository.snapshot.events.first.source,
        AttributionSource.backendConfirmed,
      );
    });
  });
}

M2UnavailableTodayClient _clientWith(
  Future<http.Response> Function(http.Request) handler, {
  Duration timeout = const Duration(seconds: 1),
}) {
  return M2UnavailableTodayClient(
    baseUrl: Uri.parse('http://127.0.0.1:8010'),
    httpClient: MockClient(handler),
    timeout: timeout,
  );
}

M2UnavailableTodayRequest _request() => M2UnavailableTodayRequest(
  eventId: _eventId,
  actorId: DemoFixture.workerId,
  occurredAt: DateTime.parse('2026-09-14T08:05:00+02:00'),
  planDayId: DemoFixture.planDayId,
);

DemoFieldRepository _connectedRepository(
  UnavailableTodayReporter reporter, {
  String Function()? eventIdFactory,
}) {
  return DemoFieldRepository(
    now: () => DateTime.parse('2026-09-14T08:05:00+02:00'),
    sickTodayReporter: reporter,
    canonicalPlanDayIds: const {
      DemoFixture.workerId: DemoFixture.planDayId,
    },
    eventIdFactory: eventIdFactory ?? () => _eventId,
  );
}

Map<String, Object?> _successResponse(
  Map<String, dynamic> request, {
  bool replayed = false,
}) => {
  'input_namespace': 'FIELD_EVENT',
  'event_id': request['event_id'],
  'server_event_id': _serverEventId,
  'processing_status': 'COMPLETED',
  'outcome': 'APPLIED',
  'replayed': replayed,
  'missing_requirements': <Object>[],
  'reason_codes': <Object>[],
  'effects': [
    {
      'effect_type': 'UNAVAILABLE_TODAY_RECORDED',
      'source_id': request['event_id'],
      'plan_day_id': request['plan_day_id'],
      'job_id': null,
      'task_id': null,
      'assignment_id': null,
      'stage_id': null,
      'directive_id': null,
      'actor_id': request['actor_id'],
      'details': {'reason': 'SICK'},
      'outbox_status': 'RECORDED',
      'external_delivery': 'NOT_IMPLEMENTED',
    },
  ],
};

Map<String, Object?> _errorResponse(
  String errorCode, {
  required String processingStatus,
}) => {
  'detail': {
    'error_code': errorCode,
    'processing_status': processingStatus,
    'retryable': false,
  },
};

SickTodayReportResult _confirmedResult(String eventId) {
  return SickTodayReportResult(
    status: SickTodayReportStatus.backendConfirmed,
    message: 'WERKcrew confirmed your sick-today report.',
    receipt: BackendFieldReceipt(
      eventId: eventId,
      serverEventId: _serverEventId,
      outcome: 'APPLIED',
      replayed: false,
    ),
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
