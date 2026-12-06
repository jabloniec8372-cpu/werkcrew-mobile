import 'package:flutter/material.dart';

import '../../domain/field_models.dart';
import '../../state/field_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_header.dart';
import '../widgets/section_label.dart';

class OwnerDirectiveScreen extends StatefulWidget {
  const OwnerDirectiveScreen({
    super.key,
    required this.controller,
    required this.workerId,
    required this.date,
  });

  final FieldController controller;
  final String workerId;
  final DateTime date;

  @override
  State<OwnerDirectiveScreen> createState() => _OwnerDirectiveScreenState();
}

class _OwnerDirectiveScreenState extends State<OwnerDirectiveScreen> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  DirectiveType _type = DirectiveType.beAtBase;
  TimeOfDay _time = const TimeOfDay(hour: 13, minute: 15);
  bool _submitting = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final worker = widget.controller.snapshot.demoUsers.firstWhere(
      (candidate) => candidate.id == widget.workerId,
    );
    final needsText = _type == DirectiveType.callCustomer;

    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: const Text('Owner directive'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
            children: [
              const AppHeader(),
              const SizedBox(height: 26),
              Text(
                'Coordinate ${worker.name}',
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'For ${_dateLabel(widget.date)} · OWNER DEMO MODE',
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: AppColors.secondaryInk),
              ),
              const SizedBox(height: 26),
              const SectionLabel('DIRECTIVE'),
              const SizedBox(height: 10),
              _DirectiveChoice(
                key: const Key('beAtBaseDirective'),
                title: 'BE AT BASE',
                detail: 'Set a time and optional short note.',
                icon: Icons.home_work_outlined,
                selected: _type == DirectiveType.beAtBase,
                onTap: () => setState(() => _type = DirectiveType.beAtBase),
              ),
              const SizedBox(height: 10),
              _DirectiveChoice(
                key: const Key('releaseDirective'),
                title: 'RELEASE AFTER CURRENT JOB',
                detail: 'Remaining free time becomes released by owner.',
                icon: Icons.event_busy_outlined,
                selected: _type == DirectiveType.releaseAfterCurrentJob,
                onTap: () => setState(
                  () => _type = DirectiveType.releaseAfterCurrentJob,
                ),
              ),
              const SizedBox(height: 10),
              _DirectiveChoice(
                key: const Key('callCustomerDirective'),
                title: 'CALL CUSTOMER',
                detail: 'Include a short purpose or context.',
                icon: Icons.phone_outlined,
                selected: _type == DirectiveType.callCustomer,
                onTap: () => setState(() => _type = DirectiveType.callCustomer),
              ),
              const SizedBox(height: 22),
              if (_type == DirectiveType.beAtBase) ...[
                OutlinedButton.icon(
                  key: const Key('directiveTimeButton'),
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule),
                  label: Text('TIME  ${_formatTimeOfDay(_time)}'),
                ),
                const SizedBox(height: 12),
              ],
              if (_type != DirectiveType.releaseAfterCurrentJob)
                TextFormField(
                  key: const Key('directiveNote'),
                  controller: _noteController,
                  maxLength: 120,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: needsText
                        ? 'PURPOSE / CONTEXT'
                        : 'OPTIONAL SHORT NOTE',
                    hintText: needsText
                        ? 'What should the worker discuss?'
                        : 'Add useful context',
                  ),
                  validator: needsText
                      ? (value) => value == null || value.trim().isEmpty
                            ? 'Add a short purpose or context.'
                            : null
                      : null,
                )
              else
                const _ReleaseExplanation(),
              const SizedBox(height: 12),
              const _TruthNote(),
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const Key('submitOwnerDirectiveButton'),
                onPressed: _submitting ? null : _submit,
                icon: const Icon(Icons.send_outlined),
                label: Text(_submitting ? 'SAVING...' : 'SEND DIRECTIVE'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'BE AT BASE TIME',
    );
    if (selected != null) setState(() => _time = selected);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    final scheduledFor = _type == DirectiveType.beAtBase
        ? DateTime(
            widget.date.year,
            widget.date.month,
            widget.date.day,
            _time.hour,
            _time.minute,
          )
        : null;
    await widget.controller.createOwnerDirective(
      workerId: widget.workerId,
      date: widget.date,
      type: _type,
      scheduledFor: scheduledFor,
      note: _noteController.text,
    );
    if (!mounted) return;
    Navigator.pop(context, true);
  }
}

class _DirectiveChoice extends StatelessWidget {
  const _DirectiveChoice({
    super.key,
    required this.title,
    required this.detail,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String detail;
  final IconData icon;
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
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                icon,
                color: selected ? AppColors.workOrange : AppColors.ink,
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 3),
                    Text(detail, style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? AppColors.workOrange : AppColors.secondaryInk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReleaseExplanation extends StatelessWidget {
  const _ReleaseExplanation();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Text(
        'The worker finishes the current assignment. Remaining free availability for this day becomes DAY RELEASED BY OWNER and is not available for reassignment.',
        style: TextStyle(color: AppColors.ink, height: 1.4),
      ),
    );
  }
}

class _TruthNote extends StatelessWidget {
  const _TruthNote();

  @override
  Widget build(BuildContext context) {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 18, color: AppColors.secondaryInk),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Owner directive · Local demo state. No approval workflow or backend action is simulated.',
            style: TextStyle(color: AppColors.secondaryInk, height: 1.4),
          ),
        ),
      ],
    );
  }
}

String _dateLabel(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day.$month.${date.year}';
}

String _formatTimeOfDay(TimeOfDay time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}
