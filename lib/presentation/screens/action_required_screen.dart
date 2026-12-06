import 'package:flutter/material.dart';

import '../../domain/field_models.dart';
import '../../state/field_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_header.dart';
import '../widgets/section_label.dart';

class ActionRequiredScreen extends StatelessWidget {
  const ActionRequiredScreen({super.key, required this.controller});

  final FieldController controller;

  @override
  Widget build(BuildContext context) {
    final snapshot = controller.snapshot;
    final unavailable =
        snapshot.worker.availability == WorkerAvailability.unavailableToday ||
        snapshot.worker.availability ==
            WorkerAvailability.unavailableRemainderOfToday;
    if (unavailable) {
      return _UnavailableActionState(
        availability: snapshot.worker.availability,
      );
    }

    final directives = snapshot.directives;
    if (directives.isEmpty) return const _EmptyActionState();
    final pendingCount = directives
        .where((directive) => directive.status == DirectiveStatus.pending)
        .length;

    return SafeArea(
      bottom: false,
      child: ListView(
        key: const PageStorageKey('action-required-scroll'),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppHeader(),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Action required',
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                  ),
                  StatusPill(
                    label: pendingCount == 0 ? 'ACKED' : 'REVIEW NEEDED',
                    foreground: pendingCount == 0
                        ? AppColors.success
                        : AppColors.workOrange,
                    background: pendingCount == 0
                        ? AppColors.successSoft
                        : AppColors.warningSoft,
                    icon: pendingCount == 0
                        ? Icons.check_circle
                        : Icons.priority_high,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                pendingCount == 0
                    ? 'All current directives have been acknowledged locally.'
                    : '$pendingCount directive${pendingCount == 1 ? '' : 's'} '
                          'need${pendingCount == 1 ? 's' : ''} delivery acknowledgement.',
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: AppColors.secondaryInk),
              ),
              const SizedBox(height: 26),
              const SectionLabel('DIRECTIVES'),
              const SizedBox(height: 10),
              for (final directive in directives) ...[
                _DirectiveCard(controller: controller, directive: directive),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _DirectiveCard extends StatelessWidget {
  const _DirectiveCard({required this.controller, required this.directive});

  final FieldController controller;
  final WorkerDirective directive;

  @override
  Widget build(BuildContext context) {
    final acknowledged = directive.status == DirectiveStatus.acknowledged;
    final inactive =
        directive.status == DirectiveStatus.inactiveForAvailability;
    final isOwnerDirective =
        directive.source == AttributionSource.ownerDirective;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: acknowledged
                        ? AppColors.successSoft
                        : AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    acknowledged
                        ? Icons.task_alt
                        : isOwnerDirective
                        ? Icons.supervisor_account_outlined
                        : Icons.notification_important_outlined,
                    color: acknowledged
                        ? AppColors.success
                        : AppColors.workOrange,
                  ),
                ),
                const Spacer(),
                if (acknowledged)
                  const StatusPill(
                    label: 'RECEIVED',
                    foreground: AppColors.success,
                    background: AppColors.successSoft,
                    icon: Icons.check_circle,
                  )
                else if (inactive)
                  const StatusPill(
                    label: 'PAUSED',
                    foreground: AppColors.danger,
                    background: AppColors.warningSoft,
                    icon: Icons.pause_circle,
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              directive.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              directive.message,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 10),
            Text(
              isOwnerDirective
                  ? 'Owner directive · ${directive.createdByName}'
                  : 'Added by WERKcrew · Demo seed',
              style: const TextStyle(
                color: AppColors.secondaryInk,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (!isOwnerDirective) ...[
              const SizedBox(height: 12),
              _AcknowledgeControl(controller: controller, directive: directive),
            ],
            if (directive.type == DirectiveType.updatedPlan) ...[
              const SizedBox(height: 22),
              const Divider(height: 1),
              const SizedBox(height: 20),
              if (directive.previousTask != null)
                _DirectiveDetail(
                  label: 'PREVIOUS TASK',
                  value: directive.previousTask!,
                  muted: true,
                ),
              if (directive.updatedInstruction != null) ...[
                const SizedBox(height: 18),
                _DirectiveDetail(
                  label: 'UPDATED INSTRUCTION',
                  value: directive.updatedInstruction!,
                ),
              ],
              const SizedBox(height: 24),
              OutlinedButton.icon(
                key: const Key('viewUpdatedPlanButton'),
                onPressed: () => _showUpdatedPlan(context, directive),
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('VIEW UPDATED PLAN'),
              ),
            ],
            if (isOwnerDirective) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ACKNOWLEDGE means “I received this directive.” '
                        'It does not mean approval.',
                        style: TextStyle(fontSize: 12, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (isOwnerDirective) ...[
              const SizedBox(height: 12),
              _AcknowledgeControl(controller: controller, directive: directive),
            ],
          ],
        ),
      ),
    );
  }

  void _showUpdatedPlan(BuildContext context, WorkerDirective directive) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 2, 22, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Updated plan',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                directive.updatedInstruction ?? directive.message,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              const Text(
                'Demo directive only. No backend plan was requested or changed.',
                style: TextStyle(color: AppColors.secondaryInk),
              ),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('CLOSE'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AcknowledgeControl extends StatelessWidget {
  const _AcknowledgeControl({
    required this.controller,
    required this.directive,
  });

  final FieldController controller;
  final WorkerDirective directive;

  @override
  Widget build(BuildContext context) {
    final acknowledged = directive.status == DirectiveStatus.acknowledged;
    final inactive =
        directive.status == DirectiveStatus.inactiveForAvailability;
    final isOwnerDirective =
        directive.source == AttributionSource.ownerDirective;
    return Column(
      children: [
        FilledButton.icon(
          key: directive.type == DirectiveType.updatedPlan
              ? const Key('acknowledgeButton')
              : ValueKey('acknowledgeButton-${directive.id}'),
          onPressed: acknowledged || inactive
              ? null
              : () async {
                  await controller.acknowledgeDirective(directive.id);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          isOwnerDirective
                              ? 'Delivery acknowledgement stored locally; this is not approval.'
                              : 'Acknowledgement saved to local demo data.',
                        ),
                      ),
                    );
                },
          icon: Icon(acknowledged ? Icons.check : Icons.task_alt),
          label: Text(acknowledged ? 'ACKNOWLEDGED' : 'ACKNOWLEDGE'),
        ),
        if (acknowledged) ...[
          const SizedBox(height: 14),
          Container(
            key: directive.type == DirectiveType.updatedPlan
                ? const Key('acknowledgementResult')
                : ValueKey('acknowledgementResult-${directive.id}'),
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: AppColors.successSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              isOwnerDirective
                  ? 'ACKED — delivery received, not approval.'
                  : 'ACKED — recorded in local demo activity.',
              style: const TextStyle(
                color: AppColors.success,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _UnavailableActionState extends StatelessWidget {
  const _UnavailableActionState({required this.availability});

  final WorkerAvailability availability;

  @override
  Widget build(BuildContext context) {
    final remainderOnly =
        availability == WorkerAvailability.unavailableRemainderOfToday;
    return SafeArea(
      bottom: false,
      child: ListView(
        key: const PageStorageKey('action-required-unavailable-scroll'),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
        children: [
          const AppHeader(),
          const SizedBox(height: 32),
          Text(
            'No action required',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Current directives are not actionable while you are unavailable '
            '${remainderOnly ? 'for the remainder of today' : 'today'}.',
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: AppColors.secondaryInk),
          ),
          const SizedBox(height: 26),
          const SectionLabel('CURRENT STATUS'),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.event_busy_outlined,
                    size: 42,
                    color: AppColors.danger,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    remainderOnly
                        ? 'UNAVAILABLE REST OF TODAY'
                        : 'UNAVAILABLE TODAY',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'Awaiting WERKcrew update. This local demo projection does '
                    'not imply a backend response or replacement plan.',
                    style: TextStyle(
                      color: AppColors.secondaryInk,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyActionState extends StatelessWidget {
  const _EmptyActionState();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
        children: [
          const AppHeader(),
          const SizedBox(height: 32),
          Text(
            'No action required',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'There are no current directives for this demo user.',
            style: TextStyle(color: AppColors.secondaryInk),
          ),
        ],
      ),
    );
  }
}

class _DirectiveDetail extends StatelessWidget {
  const _DirectiveDetail({
    required this.label,
    required this.value,
    this.muted = false,
  });

  final String label;
  final String value;
  final bool muted;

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
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: muted ? AppColors.secondaryInk : AppColors.ink),
        ),
      ],
    );
  }
}
