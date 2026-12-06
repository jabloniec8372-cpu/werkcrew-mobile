import 'package:flutter/material.dart';

import '../../domain/field_models.dart';
import '../../state/field_controller.dart';
import '../../theme/app_theme.dart';
import 'action_required_screen.dart';
import 'calendar_screen.dart';
import 'today_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final FieldController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final snapshot = widget.controller.snapshot;
        final unavailable =
            snapshot.worker.availability ==
                WorkerAvailability.unavailableToday ||
            snapshot.worker.availability ==
                WorkerAvailability.unavailableRemainderOfToday;
        final hasPendingDirective =
            !unavailable &&
            snapshot.directives.any(
              (directive) => directive.status == DirectiveStatus.pending,
            );

        return Scaffold(
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              TodayScreen(controller: widget.controller),
              CalendarScreen(controller: widget.controller),
              ActionRequiredScreen(controller: widget.controller),
            ],
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) {
                setState(() => _selectedIndex = index);
              },
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.today_outlined),
                  selectedIcon: Icon(Icons.today),
                  label: 'TODAY',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month),
                  label: 'CALENDAR',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: hasPendingDirective,
                    backgroundColor: AppColors.workOrange,
                    child: const Icon(Icons.notification_important_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: hasPendingDirective,
                    backgroundColor: AppColors.workOrange,
                    child: const Icon(Icons.notification_important),
                  ),
                  label: 'ACTION REQUIRED',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
