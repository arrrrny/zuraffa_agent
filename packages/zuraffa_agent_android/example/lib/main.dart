/// Minimal showcase for `zuraffa_agent_android`: reads the agent home and exercises the
/// secure store through the registered platform port.
///
/// Run it on an Android device with `flutter run`; the headless verification of the
/// same contract lives in `test/example_verification_test.dart`.
library;

import 'package:flutter/widgets.dart';
import 'package:zuraffa_agent_platform_interface/zuraffa_agent_platform_interface.dart';
import 'package:zuraffa_core/runtime.dart';
import 'package:zuraffa_agent_android/zuraffa_agent_android.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: Color(0xFFFFFFFF),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'zuraffa_agent_android',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12),
              Expanded(child: PlatformProbe()),
            ],
          ),
        ),
      ),
    ),
  );
}

class PlatformProbe extends StatefulWidget {
  const PlatformProbe({super.key});

  @override
  State<PlatformProbe> createState() => _PlatformProbeState();
}

class _PlatformProbeState extends State<PlatformProbe> {
  String _status = 'probing…';

  @override
  void initState() {
    super.initState();
    ZuraffaAgentAndroid.registerWith();
    _probe();
  }

  Future<void> _probe() async {
    final context = ZfaContext.root();
    final home = await zuraffaAgentPlatform.getAgentHome(context);
    final written = await zuraffaAgentPlatform.secureWrite(
      'example.token',
      'not-a-real-secret',
      context,
    );
    final read = await zuraffaAgentPlatform.secureRead(
      'example.token',
      context,
    );
    final deleted = await zuraffaAgentPlatform.secureDelete(
      'example.token',
      context,
    );
    if (!mounted) return;
    setState(() {
      _status =
          'home: ${home.valueOrNull ?? home.errorOrNull}\n'
          'secureWrite: ${written.isOk ? 'ok' : written.errorOrNull}\n'
          'secureRead: ${read.valueOrNull ?? read.errorOrNull}\n'
          'secureDelete: ${deleted.isOk ? 'ok' : deleted.errorOrNull}';
    });
  }

  @override
  Widget build(BuildContext context) => Text(
    _status,
    style: const TextStyle(fontFamily: 'monospace', color: Color(0xFF111111)),
  );
}
