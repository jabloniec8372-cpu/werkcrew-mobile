import 'package:flutter/material.dart';

import 'data/demo_field_repository.dart';
import 'data/demo_fixture.dart';
import 'data/field_repository.dart';
import 'data/m2_unavailable_today_client.dart';
import 'presentation/screens/home_shell.dart';
import 'state/field_controller.dart';
import 'theme/app_theme.dart';

class WerkcrewApp extends StatefulWidget {
  WerkcrewApp({super.key, FieldRepository? repository})
    : repository = repository ?? _demoRepository();

  final FieldRepository repository;

  @override
  State<WerkcrewApp> createState() => _WerkcrewAppState();
}

FieldRepository _demoRepository() {
  const backendBaseUrl = String.fromEnvironment(
    'WERKCREW_BACKEND_BASE_URL',
    defaultValue: 'http://127.0.0.1:8010',
  );
  return DemoFieldRepository(
    sickTodayReporter: M2UnavailableTodayClient(
      baseUrl: Uri.parse(backendBaseUrl),
    ),
    canonicalPlanDayIds: const {
      DemoFixture.workerId: DemoFixture.planDayId,
    },
  );
}

class _WerkcrewAppState extends State<WerkcrewApp> {
  late final FieldController _controller;

  @override
  void initState() {
    super.initState();
    _controller = FieldController(widget.repository);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'WERKcrew Field',
      theme: AppTheme.light,
      builder: (context, child) {
        return ColoredBox(
          color: AppColors.webCanvas,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x260E1C22),
                      blurRadius: 32,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: child,
              ),
            ),
          ),
        );
      },
      home: HomeShell(controller: _controller),
    );
  }
}
