import 'package:codespace_pilot/services/ansi_cleaner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AnsiCleaner', () {
    test('strips ANSI color and cursor codes', () {
      const raw = '\x1B[32mOK\x1B[0m \x1B[2KReady\x1B[?25h';
      expect(AnsiCleaner.strip(raw), 'OK Ready');
    });

    test('strips OSC window title sequences', () {
      const raw = '\x1B]0;user@codespace\x07hello world';
      expect(AnsiCleaner.strip(raw), 'hello world');
    });

    test('collapses carriage-return spinner redraws to final segment', () {
      const raw = 'Loading 10%\rLoading 55%\rDone!\nNext line';
      expect(AnsiCleaner.strip(raw), 'Done!\nNext line');
    });

    test('handles empty input', () {
      expect(AnsiCleaner.strip(''), '');
    });
  });
}
