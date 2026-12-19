/// Cleans raw PTY output into calm, readable plain text by stripping ANSI
/// escape sequences (CSI/OSC/colors/cursor moves) and collapsing spinner frames.
class AnsiCleaner {
  AnsiCleaner._();

  // Matches CSI sequences like ESC[32m, ESC[2K, ESC[?25l
  static final RegExp _csiPattern = RegExp(r'\x1B\[[0-?]*[ -/]*[@-~]');

  // Matches OSC sequences like ESC]0;titleBEL or ESC]0;titleESC\
  static final RegExp _oscPattern =
      RegExp(r'\x1B\][^\x07\x1B]*(?:\x07|\x1B\\)');

  // Matches remaining 2-byte ESC sequences
  static final RegExp _escPattern = RegExp(r'\x1B[@-Z\\-_]');

  // Matches non-printable control chars except \n, \r, \t
  static final RegExp _controlPattern =
      RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]');

  static String strip(String input) {
    if (input.isEmpty) return '';

    var cleaned = input
        .replaceAll(_oscPattern, '')
        .replaceAll(_csiPattern, '')
        .replaceAll(_escPattern, '')
        .replaceAll('\r\n', '\n');

    // Collapse carriage-return redraw lines (progress bars & CLI spinners)
    if (cleaned.contains('\r')) {
      final lines = cleaned.split('\n');
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (!line.contains('\r')) continue;
        final parts = line.split('\r');
        // Keep the last non-empty overwrite segment.
        var last = '';
        for (var j = parts.length - 1; j >= 0; j--) {
          if (parts[j].isNotEmpty) {
            last = parts[j];
            break;
          }
        }
        lines[i] = last;
      }
      cleaned = lines.join('\n');
    }

    return cleaned.replaceAll(_controlPattern, '');
  }
}
