// The daemon wire protocol vocabulary (ZAG-015, issue #221).
import 'package:test/test.dart';
import 'package:zuraffa_agent/src/runtime/agent_daemon_protocol.dart';

void main() {
  group('AgentDaemonException', () {
    test('toString names the code alone when there is no message', () {
      expect(
        const AgentDaemonException('unauthorized').toString(),
        'AgentDaemonException(unauthorized)',
      );
    });

    test('toString appends the message when one is present', () {
      expect(
        const AgentDaemonException('protocol_mismatch', 'server=1').toString(),
        'AgentDaemonException(protocol_mismatch): server=1',
      );
    });
  });

  test('the exit-code protocol is the documented Zuraffa set', () {
    expect(ZfaAgentExitCodes.success, 0);
    expect(ZfaAgentExitCodes.failure, 1);
    expect(ZfaAgentExitCodes.usage, 2);
    expect(ZfaAgentExitCodes.drift, 3);
    expect(ZfaAgentExitCodes.sessionLock, 4);
  });
}
