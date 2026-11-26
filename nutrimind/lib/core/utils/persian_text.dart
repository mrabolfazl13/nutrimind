/// Persian/Arabic text helpers: digit shaping, orthographic normalization
/// and search keys.
library;

const String _zero = '\u06F0';

/// Converts Latin digits to Persian digits. Never applied to stored data.
String toPersianDigits(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      buffer.writeCharCode(_zero.codeUnitAt(0) + (rune - 0x30));
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// Converts Persian/Arabic digits back to Latin digits (input parsing).
String toLatinDigits(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0x06F0 && rune <= 0x06F9) {
      buffer.writeCharCode(0x30 + (rune - 0x06F0));
    } else if (rune >= 0x0660 && rune <= 0x0669) {
      buffer.writeCharCode(0x30 + (rune - 0x0660));
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// Builds a normalized search key: lower case, Persian orthography,
/// ZWNJ/diacritics removed, Arabic letters folded to Persian ones.
String buildSearchKey(String input) {
  final lowered = input.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lowered.runes) {
    if (rune == 0x200C || rune == 0x200F || rune == 0x200E) continue;
    if (rune >= 0x064B && rune <= 0x065F) continue;
    if (rune == 0x0670) continue;
    final char = String.fromCharCode(rune);
    final folded = switch (char) {
      'ي' => 'ی',
      'ك' => 'ک',
      'ة' => 'ه',
      'أ' || 'إ' || 'آ' || 'ٱ' => 'ا',
      'ؤ' => 'و',
      'ئ' => 'ی',
      _ => char,
    };
    buffer.write(folded);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Formats a number with thousands separators, optionally with decimals.
String formatNumber(num value, {int decimals = 0}) {
  final fixed = value.toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final sign = parts.first.startsWith('-') ? '-' : '';
  final digits = parts.first.replaceAll('-', '');
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('،');
    buffer.write(digits[i]);
  }
  final tail = parts.length > 1 ? '.' + parts[1] : '';
  return sign + buffer.toString() + tail;
}
