import 'package:flutter/material.dart';

import '../../domain/field_models.dart';
import '../../state/field_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_header.dart';
import '../widgets/section_label.dart';
import 'owner_directive_screen.dart';

enum _CalendarScope { mine, company }

enum _CalendarView { day, week }

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.controller});

  final FieldController controller;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  _CalendarScope _scope = _CalendarScope.mine;
  _CalendarView _view = _CalendarView.day;
  DateTime? _selectedDate;
  String? _directiveWorkerId;

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.controller.snapshot;
    final today = _dateOnly(snapshot.generatedAt);
    final selectedDate = _selectedDate ?? today;
    final isOwner = snapshot.canViewCompanyCalendar;
    if (!isOwner && _scope == _CalendarScope.company) {
      _scope = _CalendarScope.mine;
    }

    final allEntries = _scope == _CalendarScope.company
        ? snapshot.companyCalendarEntries
        : snapshot.myCalendarEntries;
    final displayedEntries = allEntries.where((entry) {
      if (_view == _CalendarView.day) {
        return _isSameDate(entry.start, selectedDate);
      }
      final weekStart = _startOfWeek(selectedDate);
      final weekEnd = weekStart.add(const Duration(days: 7));
      return !entry.start.isBefore(weekStart) && entry.start.isBefore(weekEnd);
    }).toList()..sort((a, b) => a.start.compareTo(b.start));

    final directiveTargets = snapshot.demoUsers
        .where((worker) => worker.id != snapshot.worker.id)
        .toList();
    final selectedWorkerId =
        directiveTargets.any((worker) => worker.id == _directiveWorkerId)
        ? _directiveWorkerId
        : directiveTargets.isEmpty
        ? null
        : directiveTargets.first.id;

    return SafeArea(
      bottom: false,
      child: ListView(
        key: const PageStorageKey('calendar-scroll'),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          const AppHeader(),
          const SizedBox(height: 24),
          _DemoUserSwitcher(
            snapshot: snapshot,
            onChanged: (workerId) async {
              setState(() {
                _scope = _CalendarScope.mine;
                _directiveWorkerId = null;
                _selectedDate = null;
              });
              await widget.controller.switchDemoUser(workerId);
            },
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  _scope == _CalendarScope.company
                      ? 'Company calendar'
                      : 'My calendar',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
              ),
              if (isOwner) const _OwnerBadge(),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _scope == _CalendarScope.company
                ? 'All demo workers for the selected week.'
                : 'Your assignments and availability only.',
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: AppColors.secondaryInk),
          ),
          if (isOwner) ...[
            const SizedBox(height: 18),
            SegmentedButton<_CalendarScope>(
              key: const Key('calendarScopeControl'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: _CalendarScope.mine,
                  label: Text('MY CALENDAR'),
                  icon: Icon(Icons.person_outline),
                ),
                ButtonSegment(
                  value: _CalendarScope.company,
                  label: Text('COMPANY'),
                  icon: Icon(Icons.groups_outlined),
                ),
              ],
              selected: {_scope},
              onSelectionChanged: (selection) {
                setState(() => _scope = selection.first);
              },
            ),
          ],
          const SizedBox(height: 18),
          SegmentedButton<_CalendarView>(
            key: const Key('calendarViewControl'),
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: _CalendarView.day,
                label: Text('DAY'),
                icon: Icon(Icons.view_day_outlined),
              ),
              ButtonSegment(
                value: _CalendarView.week,
                label: Text('WEEK'),
                icon: Icon(Icons.calendar_view_week_outlined),
              ),
            ],
            selected: {_view},
            onSelectionChanged: (selection) {
              setState(() => _view = selection.first);
            },
          ),
          const SizedBox(height: 18),
          _WeekStrip(
            selectedDate: selectedDate,
            onSelected: (date) => setState(() => _selectedDate = date),
          ),
          if (isOwner && _scope == _CalendarScope.company) ...[
            const SizedBox(height: 22),
            const SectionLabel('OWNER COORDINATION'),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Create a worker directive',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Select a worker and day. Directives are stored only in local demo data.',
                      style: TextStyle(color: AppColors.secondaryInk),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      key: const Key('directiveWorkerPicker'),
                      initialValue: selectedWorkerId,
                      decoration: const InputDecoration(
                        labelText: 'WORKER',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                      items: [
                        for (final worker in directiveTargets)
                          DropdownMenuItem(
                            value: worker.id,
                            child: Text(worker.name),
                          ),
                      ],
                      onChanged: (workerId) {
                        setState(() => _directiveWorkerId = workerId);
                      },
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const Key('createOwnerDirectiveButton'),
                      onPressed: selectedWorkerId == null
                          ? null
                          : () => _openDirective(
                              context,
                              selectedWorkerId,
                              selectedDate,
                            ),
                      icon: const Icon(Icons.add_task),
                      label: const Text('CREATE OWNER DIRECTIVE'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          SectionLabel(
            _view == _CalendarView.day
                ? _dateLabel(selectedDate).toUpperCase()
                : 'WEEK OF ${_dateLabel(_startOfWeek(selectedDate)).toUpperCase()}',
          ),
          const SizedBox(height: 10),
          if (displayedEntries.isEmpty)
            const _EmptyCalendar()
          else if (_view == _CalendarView.day)
            for (final entry in displayedEntries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _CalendarEntryCard(
                  entry: entry,
                  workerName: _scope == _CalendarScope.company
                      ? _workerName(snapshot, entry.workerId)
                      : null,
                ),
              )
          else
            for (final day in _daysWithEntries(displayedEntries)) ...[
              _CalendarDayGroup(
                date: day,
                entries: displayedEntries
                    .where((entry) => _isSameDate(entry.start, day))
                    .toList(),
                snapshot: snapshot,
                showWorker: _scope == _CalendarScope.company,
              ),
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }

  Future<void> _openDirective(
    BuildContext context,
    String workerId,
    DateTime date,
  ) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OwnerDirectiveScreen(
          controller: widget.controller,
          workerId: workerId,
          date: date,
        ),
      ),
    );
    if (created == true && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Owner directive stored in local demo data.'),
          ),
        );
    }
  }
}

class _DemoUserSwitcher extends StatelessWidget {
  const _DemoUserSwitcher({required this.snapshot, required this.onChanged});

  final FieldSnapshot snapshot;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          const Icon(Icons.science_outlined, color: AppColors.workOrange),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const Key('demoUserSwitcher'),
                isExpanded: true,
                value: snapshot.worker.id,
                items: [
                  for (final worker in snapshot.demoUsers)
                    DropdownMenuItem(
                      value: worker.id,
                      child: Text(
                        '${worker.name}${worker.role == UserRole.owner ? '  ·  OWNER' : ''}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
                onChanged: (workerId) {
                  if (workerId != null) onChanged(workerId);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.selectedDate, required this.onSelected});

  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final start = _startOfWeek(selectedDate);
    return Row(
      children: [
        for (var offset = 0; offset < 7; offset++) ...[
          if (offset > 0) const SizedBox(width: 5),
          Expanded(
            child: _DayButton(
              date: start.add(Duration(days: offset)),
              selected: _isSameDate(
                start.add(Duration(days: offset)),
                selectedDate,
              ),
              onTap: onSelected,
            ),
          ),
        ],
      ],
    );
  }
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.date,
    required this.selected,
    required this.onTap,
  });

  final DateTime date;
  final bool selected;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onTap(date),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? AppColors.ink : AppColors.line),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _weekdayShort(date.weekday),
              style: TextStyle(
                color: selected ? Colors.white70 : AppColors.secondaryInk,
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${date.day}',
              style: TextStyle(
                color: selected ? Colors.white : AppColors.ink,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalendarDayGroup extends StatelessWidget {
  const _CalendarDayGroup({
    required this.date,
    required this.entries,
    required this.snapshot,
    required this.showWorker,
  });

  final DateTime date;
  final List<CalendarEntry> entries;
  final FieldSnapshot snapshot;
  final bool showWorker;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_dateLabel(date), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final entry in entries) ...[
          _CalendarEntryCard(
            entry: entry,
            workerName: showWorker
                ? _workerName(snapshot, entry.workerId)
                : null,
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _CalendarEntryCard extends StatelessWidget {
  const _CalendarEntryCard({required this.entry, this.workerName});

  final CalendarEntry entry;
  final String? workerName;

  @override
  Widget build(BuildContext context) {
    final alert =
        entry.type == CalendarEntryType.leaveEarly ||
        entry.type == CalendarEntryType.ownerReleased;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 66,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: alert ? AppColors.warningSoft : AppColors.canvas,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    _formatTime(entry.start),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatTime(entry.end),
                    style: const TextStyle(
                      color: AppColors.secondaryInk,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (workerName != null) ...[
                    Text(
                      workerName!,
                      style: const TextStyle(
                        color: AppColors.workOrange,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    entry.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    entry.subtitle,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    entry.sourceDetail,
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
      ),
    );
  }
}

class _OwnerBadge extends StatelessWidget {
  const _OwnerBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(100),
      ),
      child: const Text(
        'OWNER',
        style: TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _EmptyCalendar extends StatelessWidget {
  const _EmptyCalendar();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Row(
          children: [
            const Icon(Icons.event_available_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'No demo calendar entries for this day.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<DateTime> _daysWithEntries(List<CalendarEntry> entries) {
  final result = <DateTime>[];
  for (final entry in entries) {
    final day = _dateOnly(entry.start);
    if (!result.any((candidate) => _isSameDate(candidate, day))) {
      result.add(day);
    }
  }
  return result;
}

String _workerName(FieldSnapshot snapshot, String workerId) {
  return snapshot.demoUsers.firstWhere((worker) => worker.id == workerId).name;
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

DateTime _startOfWeek(DateTime value) {
  return _dateOnly(value).subtract(Duration(days: value.weekday - 1));
}

bool _isSameDate(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

String _formatTime(DateTime value) {
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

String _dateLabel(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${_weekdayLong(date.weekday)}, ${date.day} ${months[date.month - 1]}';
}

String _weekdayShort(int weekday) {
  return const ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'][weekday - 1];
}

String _weekdayLong(int weekday) {
  return const [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ][weekday - 1];
}
