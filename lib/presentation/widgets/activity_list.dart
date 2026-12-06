import 'package:flutter/material.dart';

import '../../domain/field_models.dart';
import '../../theme/app_theme.dart';

class ActivityList extends StatelessWidget {
  const ActivityList({super.key, required this.events});

  final List<FieldEvent> events;

  @override
  Widget build(BuildContext context) {
    final visibleEvents = events.take(4).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Column(
          children: [
            for (var index = 0; index < visibleEvents.length; index++) ...[
              _ActivityRow(event: visibleEvents[index]),
              if (index != visibleEvents.length - 1)
                const Divider(height: 1, indent: 44),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.event});

  final FieldEvent event;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _iconBackground(event.type),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              _eventIcon(event.type),
              size: 17,
              color: _iconColor(event.type),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        event.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatTime(event.occurredAt),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  event.detail,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 5),
                Text(
                  _sourceLabel(event.source),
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

  static String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  static IconData _eventIcon(FieldEventType type) => switch (type) {
    FieldEventType.planReady => Icons.assignment_turned_in_outlined,
    FieldEventType.onMyWay => Icons.route_outlined,
    FieldEventType.sickToday => Icons.personal_injury_outlined,
    FieldEventType.problem => Icons.report_problem_outlined,
    FieldEventType.siteCondition => Icons.construction_outlined,
    FieldEventType.note => Icons.note_alt_outlined,
    FieldEventType.earlyLeaveReported => Icons.more_time_outlined,
    FieldEventType.ownerDirectiveCreated => Icons.supervisor_account_outlined,
    FieldEventType.directiveAcknowledged => Icons.task_alt_outlined,
  };

  static Color _iconColor(FieldEventType type) => switch (type) {
    FieldEventType.onMyWay ||
    FieldEventType.directiveAcknowledged => AppColors.success,
    FieldEventType.sickToday ||
    FieldEventType.problem ||
    FieldEventType.earlyLeaveReported => AppColors.danger,
    FieldEventType.ownerDirectiveCreated => AppColors.workOrange,
    _ => AppColors.ink,
  };

  static Color _iconBackground(FieldEventType type) => switch (type) {
    FieldEventType.onMyWay ||
    FieldEventType.directiveAcknowledged => AppColors.successSoft,
    FieldEventType.sickToday ||
    FieldEventType.problem ||
    FieldEventType.earlyLeaveReported ||
    FieldEventType.ownerDirectiveCreated => AppColors.warningSoft,
    _ => AppColors.canvas,
  };

  static String _sourceLabel(AttributionSource source) => switch (source) {
    AttributionSource.workerReported => 'Worker reported · Demo/local state',
    AttributionSource.ownerDirective => 'Owner directive · Demo/local state',
    AttributionSource.werkcrewDemoSeed => 'Added by WERKcrew · Demo seed',
    AttributionSource.demoLocalState => 'Demo/local state',
    AttributionSource.backendConfirmed => 'Backend confirmed · Canonical M2',
  };
}
