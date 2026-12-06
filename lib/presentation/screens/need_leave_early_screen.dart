import 'package:flutter/material.dart';

import '../../domain/field_models.dart';
import '../../state/field_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_header.dart';
import '../widgets/section_label.dart';

enum _LeaveTiming { inThirtyMinutes, chooseTime }

class NeedLeaveEarlyScreen extends StatefulWidget {
  const NeedLeaveEarlyScreen({super.key, required this.controller});

  final FieldController controller;

  @override
  State<NeedLeaveEarlyScreen> createState() => _NeedLeaveEarlyScreenState();
}

class _NeedLeaveEarlyScreenState extends State<NeedLeaveEarlyScreen> {
  _LeaveTiming _timing = _LeaveTiming.inThirtyMinutes;
  EarlyLeaveReason? _reason;
  TimeOfDay? _chosenTime;
  DateTime? _submittedLeaveAt;
  bool _submitting = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    if (_submittedLeaveAt != null) {
      return _Receipt(
        leaveAt: _submittedLeaveAt!,
        onDone: () => Navigator.pop(context, true),
      );
    }

    final now = widget.controller.snapshot.generatedAt;
    final effectiveAt = _effectiveAt(now);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            const AppHeader(),
            const SizedBox(height: 30),
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.more_time_outlined,
                color: AppColors.workOrange,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Need to leave early',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Report when you need to leave. This is an operational fact, not an approval request.',
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: AppColors.secondaryInk),
            ),
            const SizedBox(height: 26),
            const SectionLabel('LEAVE TIME'),
            const SizedBox(height: 10),
            SegmentedButton<_LeaveTiming>(
              key: const Key('leaveTimingControl'),
              segments: const [
                ButtonSegment(
                  value: _LeaveTiming.inThirtyMinutes,
                  label: Text('IN 30 MINUTES'),
                  icon: Icon(Icons.timer_outlined),
                ),
                ButtonSegment(
                  value: _LeaveTiming.chooseTime,
                  label: Text('CHOOSE TIME'),
                  icon: Icon(Icons.schedule),
                ),
              ],
              selected: {_timing},
              showSelectedIcon: false,
              onSelectionChanged: (selection) {
                setState(() {
                  _timing = selection.first;
                  _error = null;
                });
                if (_timing == _LeaveTiming.chooseTime && _chosenTime == null) {
                  _chooseTime();
                }
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('selectedLeaveTime'),
              onPressed: _timing == _LeaveTiming.chooseTime
                  ? _chooseTime
                  : null,
              icon: const Icon(Icons.schedule),
              label: Text(
                effectiveAt == null
                    ? 'SELECT A TIME'
                    : 'LEAVE AT ${_formatTime(effectiveAt)}',
              ),
            ),
            const SizedBox(height: 26),
            const SectionLabel('REASON CATEGORY'),
            const SizedBox(height: 10),
            _ReasonChoice(
              key: const Key('personalReason'),
              label: 'PERSONAL',
              selected: _reason == EarlyLeaveReason.personal,
              onTap: () => setState(() {
                _reason = EarlyLeaveReason.personal;
                _error = null;
              }),
            ),
            const SizedBox(height: 10),
            _ReasonChoice(
              key: const Key('familyEmergencyReason'),
              label: 'FAMILY EMERGENCY',
              selected: _reason == EarlyLeaveReason.familyEmergency,
              onTap: () => setState(() {
                _reason = EarlyLeaveReason.familyEmergency;
                _error = null;
              }),
            ),
            const SizedBox(height: 8),
            const Text(
              'No detailed private explanation is required.',
              style: TextStyle(color: AppColors.secondaryInk, fontSize: 12),
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                _error!,
                key: const Key('leaveEarlyError'),
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('submitLeaveEarlyButton'),
              onPressed: _submitting ? null : _submit,
              icon: const Icon(Icons.send_outlined),
              label: Text(_submitting ? 'SAVING…' : 'REPORT NEED TO LEAVE'),
            ),
            const SizedBox(height: 12),
            const Text(
              'DEMO — this fact is stored locally and is not sent to a backend.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.secondaryInk, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  DateTime? _effectiveAt(DateTime now) {
    if (_timing == _LeaveTiming.inThirtyMinutes) {
      return now.add(const Duration(minutes: 30));
    }
    final selected = _chosenTime;
    if (selected == null) return null;
    return DateTime(
      now.year,
      now.month,
      now.day,
      selected.hour,
      selected.minute,
    );
  }

  Future<void> _chooseTime() async {
    final now = widget.controller.snapshot.generatedAt;
    final initial = TimeOfDay.fromDateTime(now.add(const Duration(hours: 1)));
    final selected = await showTimePicker(
      context: context,
      initialTime: _chosenTime ?? initial,
      helpText: 'CHOOSE LEAVE TIME',
    );
    if (selected == null || !mounted) return;
    setState(() {
      _chosenTime = selected;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final now = widget.controller.snapshot.generatedAt;
    final leaveAt = _effectiveAt(now);
    if (_reason == null) {
      setState(() => _error = 'Choose a reason category.');
      return;
    }
    if (leaveAt == null || !leaveAt.isAfter(now)) {
      setState(() => _error = 'Choose a time later today.');
      return;
    }

    setState(() => _submitting = true);
    await widget.controller.reportNeedToLeaveEarly(
      leaveAt: leaveAt,
      reason: _reason!,
    );
    if (!mounted) return;
    setState(() {
      _submittedLeaveAt = leaveAt;
      _submitting = false;
    });
  }
}

class _ReasonChoice extends StatelessWidget {
  const _ReasonChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: selected ? AppColors.warningSoft : AppColors.surface,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? AppColors.workOrange : AppColors.secondaryInk,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt({required this.leaveAt, required this.onDone});

  final DateTime leaveAt;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const AppHeader(),
            const SizedBox(height: 48),
            Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(
                color: AppColors.successSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle,
                color: AppColors.success,
                size: 38,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'RECEIVED BY WERKcrew',
              key: const Key('leaveEarlyReceived'),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'You need to leave at ${_formatTime(leaveAt)}.\n\n'
                  'Secure the work area before leaving.\n\n'
                  'WERKcrew is checking the impact on today’s plan.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'LOCAL DEMO RECEIPT — no backend received this report and no replan has been created.',
              style: TextStyle(
                color: AppColors.secondaryInk,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 30),
            FilledButton(
              key: const Key('backToTodayButton'),
              onPressed: onDone,
              child: const Text('BACK TO TODAY'),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatTime(DateTime value) {
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}
