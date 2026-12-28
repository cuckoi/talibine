import 'package:flutter/services.dart';

/// 1234567 -> "1.234.567" (Turkish thousands separator).
String groupDigits(String digits) =>
    digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

/// Price for display: "1.234.567 ₺", or "-" when empty.
String formatMoney(dynamic v) {
  final n = num.tryParse('${v ?? ''}');
  if (n == null) return '-';
  return '${groupDigits(n.round().toString())} ₺';
}

/// "1.000.000" -> 1000000 (null when empty).
int? parseMoney(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  final digits = '$v'.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.isEmpty ? null : int.parse(digits);
}

/// Prefill text for a money field: 1000000 -> "1.000.000".
String moneyText(dynamic v) {
  final n = parseMoney(v is num ? v.round() : v);
  return n == null ? '' : groupDigits(n.toString());
}

/// Formats as you type: keeps only digits and inserts a dot every 3 digits.
class MoneyInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final text = groupDigits(digits.replaceFirst(RegExp(r'^0+(?=\d)'), ''));
    // keep the caret after the same number of digits as before formatting
    final digitsBeforeCaret = newValue.text
        .substring(0, newValue.selection.end.clamp(0, newValue.text.length))
        .replaceAll(RegExp(r'[^0-9]'), '')
        .length;
    var seen = 0, offset = 0;
    while (offset < text.length && seen < digitsBeforeCaret) {
      if (text[offset] != '.') seen++;
      offset++;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

/// Server timestamps are UTC ISO-8601 ("...Z"); show them in local time.
DateTime? parseTimestamp(dynamic v) {
  if (v == null || v == '') return null;
  final s = '$v';
  final hasZone = s.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(s);
  return DateTime.tryParse(hasZone ? s : '${s}Z')?.toLocal();
}

String _two(int n) => n.toString().padLeft(2, '0');

/// dd.MM.yyyy HH:mm
String formatDate(DateTime d) =>
    '${_two(d.day)}.${_two(d.month)}.${d.year} ${_two(d.hour)}:${_two(d.minute)}';

/// Turkish-aware sort key: lowercases and folds diacritics so Dart's default
/// UTF-16 comparison still produces an alphabetical list for TR characters.
String _foldTr(String s) => s
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ğ', 'g')
    .replaceAll('ş', 's')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c');

int trCompare(String a, String b) => _foldTr(a).compareTo(_foldTr(b));

List<String> sortedTr(Iterable<String> items) =>
    items.toList()..sort(trCompare);

/// "`user` tarafından 05.12.2026 19:22 tarihinde eklendi"
String addedStamp(dynamic by, dynamic insertedAt) {
  final d = parseTimestamp(insertedAt);
  final who = (by == null || by == '') ? '' : '$by tarafından ';
  return d == null ? '${who}eklendi'.trim() : '$who${formatDate(d)} tarihinde eklendi';
}

/// "05.12.2026 20:01 tarihinde güncellendi", or null when never edited.
String? updatedStamp(dynamic insertedAt, dynamic updatedAt) {
  final i = parseTimestamp(insertedAt), u = parseTimestamp(updatedAt);
  if (i == null || u == null || u.difference(i).inMinutes < 1) return null;
  return '${formatDate(u)} tarihinde güncellendi';
}
