import 'package:codespace_pilot/models/codespace.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Codespace.fromJson', () {
    test('parses valid gh codespace list payload', () {
      final cs = Codespace.fromJson({
        'name': 'super-duper-fishstick-q4x9',
        'displayName': 'super-duper-fishstick',
        'repository': 'octocat/super-duper-fishstick',
        'state': 'Available',
        'machineName': '4-core',
        'lastUsedAt': '2026-12-19T20:00:00Z',
      });

      expect(cs.name, 'super-duper-fishstick-q4x9');
      expect(cs.repoShort, 'super-duper-fishstick');
      expect(cs.isAvailable, isTrue);
      expect(cs.isShutdown, isFalse);
      expect(cs.machineName, '4-core');
      expect(cs.lastUsedAt, isNotNull);
    });

    test('falls back cleanly when optional fields are missing', () {
      final cs = Codespace.fromJson({
        'name': 'minimal-space-123',
        'state': 'Shutdown',
      });

      expect(cs.displayName, 'minimal-space-123');
      expect(cs.repository, 'unknown/repo');
      expect(cs.isShutdown, isTrue);
      expect(cs.machineName, isNull);
    });
  });
}
