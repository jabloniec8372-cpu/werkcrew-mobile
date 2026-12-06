import 'package:flutter/material.dart';

import '../../domain/field_models.dart';
import '../../state/field_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/activity_list.dart';
import '../widgets/app_header.dart';
import '../widgets/section_label.dart';
import 'need_leave_early_screen.dart';
import 'report_exception_screen.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.controller});

  final FieldController controller;

  @override
  Widget build(BuildContext context) {
    final snapshot = controller.snapshot;
    final worker = snapshot.worker;
    final isAvailable = worker.availability == WorkerAvailability.available;
    final availabilityLabel = switch (worker.availability) {
      WorkerAvailability.available => 'AVAILABLE',
      WorkerAvailability.unavailableToday => 'UNAVAILABLE TODAY',
      WorkerAvailability.unavailableRemainderOfToday =>
        'UNAVAILABLE REST OF TODAY',
      WorkerAvailability.ownerReleasedToday => 'OWNER RELEASED',
    };
    final availabilityColor = isAvailable
        ? AppColors.success
        : AppColors.danger;
    final sickResult = controller.lastSickTodayResult;
    final canRetrySick = sickResult != null && !sickResult.isConfirmed;

    return SafeArea(
      bottom: false,
      child: ListView(
        key: const PageStorageKey('today-scroll'),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppHeader(),
              const SizedBox(height: 28),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'GOOD MORNING',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          worker.name,
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  StatusPill(
                    key: const Key('availabilityStatus'),
                    label: availabilityLabel,
                    foreground: availabilityColor,
                    background: isAvailable
                        ? AppColors.successSoft
                        : AppColors.warningSoft,
                    icon: isAvailable ? Icons.check_circle : Icons.block,
                  ),
                ],
              ),
              const SizedBox(height: 30),
              const SectionLabel("TODAY'S PLAN"),
              const SizedBox(height: 10),
              _PlanCard(
                plan: snapshot.plan,
                availability: worker.availability,
                earlyLeaveChange: snapshot.earlyLeaveChange,
                backendReceipt: snapshot.latestBackendReceipt,
                controller: controller,
              ),
              const SizedBox(height: 30),
              const SectionLabel('REPORT AN EXCEPTION'),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ExceptionAction(
                      key: const Key('sickTodayButton'),
                      icon: Icons.personal_injury_outlined,
                      label: controller.sickTodaySending
                          ? 'SENDING...'
                          : canRetrySick
                          ? 'RETRY SICK REPORT'
                          : 'SICK TODAY',
                      color: AppColors.danger,
                      enabled: isAvailable && !controller.sickTodaySending,
                      onTap: () => _confirmSickToday(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ExceptionAction(
                      key: const Key('reportProblemButton'),
                      icon: Icons.report_problem_outlined,
                      label: 'REPORT PROBLEM',
                      onTap: () =>
                          _openReport(context, ExceptionReportType.problem),
                    ),
                  ),
                ],
              ),
              if (controller.sickTodaySending ||
                  (sickResult != null && !sickResult.isConfirmed)) ...[
                const SizedBox(height: 10),
                _SickReportStatus(
                  sending: controller.sickTodaySending,
                  result: sickResult,
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _ExceptionAction(
                      key: const Key('siteConditionButton'),
                      icon: Icons.construction_outlined,
                      label: 'SITE CONDITION',
                      onTap: () => _openReport(
                        context,
                        ExceptionReportType.siteCondition,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ExceptionAction(
                      key: const Key('addNoteButton'),
                      icon: Icons.note_alt_outlined,
                      label: 'ADD NOTE',
                      onTap: () =>
                          _openReport(context, ExceptionReportType.note),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _ExceptionAction(
                key: const Key('leaveEarlyButton'),
                icon: Icons.more_time_outlined,
                label: 'NEED TO LEAVE EARLY',
                color: AppColors.workOrange,
                enabled: isAvailable,
                onTap: () => _openEarlyLeave(context),
              ),
              const SizedBox(height: 30),
              const SectionLabel('RECENT ACTIVITY'),
              const SizedBox(height: 10),
              ActivityList(events: snapshot.events),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSickToday(BuildContext context) async {
    final backendConnected = controller.snapshot.sickTodayBackendConnected;
    final retrying =
        controller.lastSickTodayResult != null &&
        !controller.lastSickTodayResult!.isConfirmed;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.personal_injury_outlined,
          color: AppColors.danger,
        ),
        title: Text(
          retrying ? 'Retry sick-today report?' : 'Report sick today?',
        ),
        content: Text(
          backendConnected
              ? '${retrying ? 'Retrying sends the same event identity. ' : ''}'
                    'This sends a canonical unavailable-today fact to the real WERKcrew M2 endpoint. '
                    'Your availability changes only after an APPLIED backend receipt. '
                    'The displayed assignment remains a demo fixture.'
              : 'This demo will record the fact locally and set your availability '
                    'to UNAVAILABLE TODAY. No backend decision is simulated.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            key: const Key('confirmSickButton'),
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('CONFIRM SICK TODAY'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final result = await controller.reportSickToday();
    if (!context.mounted) return;
    _showLocalConfirmation(context, result.message);
  }

  Future<void> _openReport(
    BuildContext context,
    ExceptionReportType type,
  ) async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ReportExceptionScreen(controller: controller, reportType: type),
      ),
    );
    if (submitted == true && context.mounted) {
      _showLocalConfirmation(context, 'Field event saved to local demo data.');
    }
  }

  Future<void> _openEarlyLeave(BuildContext context) async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NeedLeaveEarlyScreen(controller: controller),
      ),
    );
    if (submitted == true && context.mounted) {
      _showLocalConfirmation(
        context,
        'Early-leave fact stored in local demo data.',
      );
    }
  }

  void _showLocalConfirmation(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.availability,
    required this.earlyLeaveChange,
    required this.backendReceipt,
    required this.controller,
  });

  final DayPlan plan;
  final WorkerAvailability availability;
  final EarlyLeaveChange? earlyLeaveChange;
  final BackendFieldReceipt? backendReceipt;
  final FieldController controller;

  @override
  Widget build(BuildContext context) {
    final paused =
        availability == WorkerAvailability.unavailableToday ||
        availability == WorkerAvailability.unavailableRemainderOfToday ||
        plan.status == DayPlanStatus.pausedAwaitingWerkcrewUpdate;
    final released =
        availability == WorkerAvailability.ownerReleasedToday ||
        plan.status == DayPlanStatus.ownerReleased;
    final onMyWay =
        !paused && !released && plan.status == DayPlanStatus.onMyWay;
    final futureLeave =
        earlyLeaveChange != null &&
        availability == WorkerAvailability.available &&
        !paused &&
        !released;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 7,
            decoration: const BoxDecoration(
              color: AppColors.workOrange,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 19, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  key: const Key('demoAssignmentLabel'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: const Text(
                    'DEMO FIXTURE',
                    style: TextStyle(
                      color: AppColors.secondaryInk,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plan.project,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 18,
                                color: AppColors.secondaryInk,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                plan.location,
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (released)
                      const StatusPill(
                        label: 'OWNER RELEASED',
                        foreground: AppColors.danger,
                        background: AppColors.warningSoft,
                        icon: Icons.event_busy,
                      )
                    else if (paused)
                      const StatusPill(
                        label: 'PAUSED',
                        foreground: AppColors.danger,
                        background: AppColors.warningSoft,
                        icon: Icons.pause_circle,
                      )
                    else if (onMyWay)
                      const StatusPill(
                        label: 'ON MY WAY',
                        foreground: AppColors.success,
                        background: AppColors.successSoft,
                        icon: Icons.route,
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                const Divider(height: 1),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _PlanDetail(label: 'TASK', value: plan.task),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _PlanDetail(
                        label: 'PLANNED',
                        value: plan.plannedTime,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 17),
                _PlanDetail(label: 'VEHICLE', value: plan.vehicle),
                if (futureLeave) ...[
                  const SizedBox(height: 20),
                  _EarlyLeaveBanner(change: earlyLeaveChange!),
                ],
                if (released) ...[
                  const SizedBox(height: 20),
                  const _PlanStateBanner(
                    icon: Icons.event_busy_outlined,
                    title: 'DAY RELEASED BY OWNER',
                    message:
                        'Remaining availability is not open for reassignment.',
                    attribution: 'Owner directive · Demo/local state',
                  ),
                ],
                if (paused) ...[
                  const SizedBox(height: 20),
                  _PlanStateBanner(
                    icon: Icons.pause_circle_outline,
                    title: 'AWAITING WERKCREW UPDATE',
                    message:
                        availability ==
                            WorkerAvailability.unavailableRemainderOfToday
                        ? 'Unavailable for the remainder of today. Tomorrow’s availability is unchanged.'
                        : backendReceipt != null
                        ? 'Backend confirmed unavailable today. The displayed assignment is still a demo fixture; no replacement plan has been received.'
                        : 'Assignment paused in local demo state. No replacement plan has been created.',
                    attribution: backendReceipt != null
                        ? 'Backend confirmed · Canonical M2'
                        : 'Worker reported · Demo/local state',
                  ),
                ],
                if (backendReceipt != null) ...[
                  const SizedBox(height: 12),
                  _BackendReceiptCard(receipt: backendReceipt!),
                ],
                const SizedBox(height: 22),
                if (released)
                  const _CurrentWorkState(
                    key: Key('ownerReleasedStatus'),
                    icon: Icons.event_busy,
                    label: 'DAY RELEASED BY OWNER',
                  )
                else if (paused)
                  _CurrentWorkState(
                    key: const Key('workPausedStatus'),
                    icon: Icons.pause,
                    label:
                        availability ==
                            WorkerAvailability.unavailableRemainderOfToday
                        ? 'UNAVAILABLE FOR REMAINDER OF TODAY'
                        : 'WORK PAUSED — UNAVAILABLE TODAY',
                  )
                else
                  FilledButton.icon(
                    key: const Key('onWayButton'),
                    onPressed: onMyWay
                        ? null
                        : () async {
                            await controller.markOnMyWay();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Departure status saved to local demo data.',
                                  ),
                                ),
                              );
                          },
                    icon: Icon(onMyWay ? Icons.check : Icons.route_outlined),
                    label: Text(onMyWay ? 'ON MY WAY' : "I'M ON MY WAY"),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SickReportStatus extends StatelessWidget {
  const _SickReportStatus({required this.sending, required this.result});

  final bool sending;
  final SickTodayReportResult? result;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key(sending ? 'sickSendingStatus' : 'sickErrorStatus'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: sending ? AppColors.canvas : AppColors.warningSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (sending)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          else
            const Icon(Icons.cloud_off_outlined, color: AppColors.danger),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sending ? 'SENDING TO WERKcrew' : 'NOT BACKEND CONFIRMED',
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sending
                      ? 'Waiting for the canonical M2 receipt. Availability is unchanged while this is pending.'
                      : result?.message ??
                            'Your availability has not changed. You can retry.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BackendReceiptCard extends StatelessWidget {
  const _BackendReceiptCard({required this.receipt});

  final BackendFieldReceipt receipt;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('backendReceipt'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.successSoft,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.verified_outlined, color: AppColors.success, size: 20),
              SizedBox(width: 8),
              Text(
                'BACKEND CONFIRMED',
                style: TextStyle(
                  color: AppColors.success,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.65,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            '${receipt.outcome} · ${receipt.replayed ? 'VALID REPLAY' : 'ORIGINAL RECEIPT'}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 5),
          Text(
            'Server event ${receipt.serverEventId}',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _EarlyLeaveBanner extends StatelessWidget {
  const _EarlyLeaveBanner({required this.change});

  final EarlyLeaveChange change;

  @override
  Widget build(BuildContext context) {
    return _PlanStateBanner(
      icon: Icons.more_time_outlined,
      title: 'LEAVING EARLY AT ${_formatTime(change.effectiveAt)}',
      message: 'Current assignment remains active until the reported time.',
      attribution: 'Worker reported · Demo/local state',
    );
  }
}

class _PlanStateBanner extends StatelessWidget {
  const _PlanStateBanner({
    required this.icon,
    required this.title,
    required this.message,
    required this.attribution,
  });

  final IconData icon;
  final String title;
  final String message;
  final String attribution;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.55,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    color: AppColors.secondaryInk,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  attribution,
                  style: const TextStyle(
                    color: AppColors.secondaryInk,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentWorkState extends StatelessWidget {
  const _CurrentWorkState({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatTime(DateTime value) {
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

class _PlanDetail extends StatelessWidget {
  const _PlanDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.secondaryInk,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
          ),
        ),
        const SizedBox(height: 5),
        Text(value, style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}

class _ExceptionAction extends StatelessWidget {
  const _ExceptionAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.ink,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Card(
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 92),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: color, size: 25),
                  const SizedBox(height: 12),
                  Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
