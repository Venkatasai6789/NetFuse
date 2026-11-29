import 'package:flutter_test/flutter_test.dart';
import 'package:netfuse/core/error/app_failure.dart';
import 'package:netfuse/data/bridge/bond_api.g.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';

void main() {
  group('AppFailure error-code mapping (FLOW §6.2)', () {
    test('every catalogued code maps to its specific AppFailure type', () {
      expect(allCataloguedErrorCodes.length, 16);
      for (final code in allCataloguedErrorCodes) {
        final failure = failureFromCode(code);
        expect(failure.code, code);
        if (code == 'GEN-000') {
          expect(failure, isA<UnknownFailure>());
        } else {
          expect(
            failure,
            isNot(isA<UnknownFailure>()),
            reason: 'Code $code must map to a dedicated AppFailure subclass',
          );
        }
      }
    });

    test('unknown codes safely map to UnknownFailure without text leakage', () {
      final f = failureFromCode('UNEXPECTED-999');
      expect(f, isA<UnknownFailure>());
      expect(f.code, 'GEN-000');
    });
  });

  group('FakeBondHostApi scenario coverage', () {
    test('every TunnelPhase value has an explicit scripted snapshot', () {
      for (final phase in TunnelPhase.values) {
        final snap = FakeBondHostApi.snapshotForPhase(phase);
        expect(snap.phase, phase);
      }
    });

    test('connect transitions through preparing -> discoveringLinks -> handshaking -> bonded', () async {
      final fake = FakeBondHostApi(enableLiveJitter: false, stepScale: 0.01);
      addTearDown(fake.dispose);

      final seen = <TunnelPhase>[];
      final sub = fake.snapshots.listen((s) => seen.add(s.phase));
      addTearDown(sub.cancel);

      await fake.connect('in-maa-1');
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(
        seen,
        containsAllInOrder([
          TunnelPhase.preparing,
          TunnelPhase.discoveringLinks,
          TunnelPhase.handshaking,
          TunnelPhase.bonded,
        ]),
      );
    });
  });
}
