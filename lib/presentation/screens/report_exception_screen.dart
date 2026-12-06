import 'package:flutter/material.dart';

import '../../domain/field_models.dart';
import '../../state/field_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_header.dart';

class ReportExceptionScreen extends StatefulWidget {
  const ReportExceptionScreen({
    super.key,
    required this.controller,
    required this.reportType,
  });

  final FieldController controller;
  final ExceptionReportType reportType;

  @override
  State<ReportExceptionScreen> createState() => _ReportExceptionScreenState();
}

class _ReportExceptionScreenState extends State<ReportExceptionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  bool _submitting = false;
  bool _photoPlaceholderUsed = false;

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = _ReportConfig.forType(widget.reportType);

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
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            children: [
              const Align(alignment: Alignment.centerLeft, child: AppHeader()),
              const SizedBox(height: 30),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(config.icon, color: AppColors.workOrange),
              ),
              const SizedBox(height: 18),
              Text(
                config.title,
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 8),
              Text(
                config.prompt,
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: AppColors.secondaryInk),
              ),
              const SizedBox(height: 24),
              TextFormField(
                key: const Key('exceptionDescription'),
                controller: _descriptionController,
                autofocus: false,
                minLines: 5,
                maxLines: 7,
                maxLength: 240,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: config.fieldLabel,
                  hintText: config.hint,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please add a short description.';
                  }
                  return null;
                },
              ),
              if (widget.reportType == ExceptionReportType.siteCondition) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('addPhotoButton'),
                  onPressed: _markPhotoPlaceholder,
                  icon: Icon(
                    _photoPlaceholderUsed
                        ? Icons.check_circle_outline
                        : Icons.add_a_photo_outlined,
                  ),
                  label: Text(
                    _photoPlaceholderUsed
                        ? 'PHOTO PLACEHOLDER SELECTED'
                        : 'ADD PHOTO',
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Placeholder only — capture and cloud upload are not connected.',
                  style: TextStyle(color: AppColors.secondaryInk, fontSize: 12),
                ),
              ],
              const SizedBox(height: 22),
              FilledButton.icon(
                key: const Key('submitExceptionButton'),
                onPressed: _submitting ? null : _submit,
                icon: const Icon(Icons.send_outlined),
                label: Text(_submitting ? 'SAVING…' : 'SUBMIT FIELD EVENT'),
              ),
              const SizedBox(height: 13),
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 17,
                    color: AppColors.secondaryInk,
                  ),
                  SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'This demo slice saves the event to local demo data only.',
                      style: TextStyle(
                        color: AppColors.secondaryInk,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _markPhotoPlaceholder() {
    setState(() => _photoPlaceholderUsed = true);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Photo placeholder only — no file was uploaded.'),
        ),
      );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    await widget.controller.submitException(
      type: widget.reportType,
      description: _descriptionController.text.trim(),
    );
    if (!mounted) return;
    Navigator.pop(context, true);
  }
}

class _ReportConfig {
  const _ReportConfig({
    required this.title,
    required this.prompt,
    required this.fieldLabel,
    required this.hint,
    required this.icon,
  });

  final String title;
  final String prompt;
  final String fieldLabel;
  final String hint;
  final IconData icon;

  factory _ReportConfig.forType(ExceptionReportType type) => switch (type) {
    ExceptionReportType.problem => const _ReportConfig(
      title: 'Report problem',
      prompt: 'Describe the issue that is blocking or affecting the work.',
      fieldLabel: 'Problem description',
      hint: 'Example: Material delivery has not arrived.',
      icon: Icons.report_problem_outlined,
    ),
    ExceptionReportType.siteCondition => const _ReportConfig(
      title: 'Site condition',
      prompt: 'Record a meaningful condition you found at the work site.',
      fieldLabel: 'Condition description',
      hint: 'Example: Existing wall is damp near the shower.',
      icon: Icons.construction_outlined,
    ),
    ExceptionReportType.note => const _ReportConfig(
      title: 'Add note',
      prompt: 'Add a short factual note for today’s work.',
      fieldLabel: 'Note',
      hint: 'Write a concise field note.',
      icon: Icons.note_alt_outlined,
    ),
  };
}
