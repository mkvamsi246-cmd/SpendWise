import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Indian currency, date-key, and display formatters for SpendWise.
abstract final class Formatters {
  static final NumberFormat _inrWhole = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _inrDecimal = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _indianGrouping = NumberFormat.decimalPattern('en_IN');

  static final DateFormat _dayKeyFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _monthKeyFormat = DateFormat('yyyy-MM');
  static final DateFormat _fullDayNameFormat = DateFormat('EEEE');
  static final DateFormat _shortDayNameFormat = DateFormat('EEE');
  static final DateFormat _shortDateFormat = DateFormat('EEE, d MMM');
  static final DateFormat _dayMonthYearFormat = DateFormat('d MMM yyyy');
  static final DateFormat _monthYearFormat = DateFormat('MMMM yyyy');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  /// Formats [amount] in ₹ using Indian digit grouping (e.g. ₹1,24,500).
  ///
  /// When [decimalDigits] is null, fractional values display two decimals and
  /// whole-rupee values omit trailing `.00`.
  static String currency(num amount, {int? decimalDigits}) {
    final bool isNegative = amount < 0;
    final double absValue = amount.abs().toDouble();

    final bool useDecimals =
        decimalDigits != null
            ? decimalDigits > 0
            : (absValue - absValue.roundToDouble()).abs() > 0.004;

    final String formatted =
        useDecimals ? _inrDecimal.format(absValue) : _inrWhole.format(absValue);
    return isNegative ? '-$formatted' : formatted;
  }

  /// Formats an unsigned integer/decimal string with Indian grouping (no ₹ symbol).
  static String formatIndianGrouping(num value) {
    final double absValue = value.abs().toDouble();
    if ((absValue - absValue.roundToDouble()).abs() <= 0.004) {
      return _indianGrouping.format(absValue.round());
    }
    final List<String> parts = absValue.toStringAsFixed(2).split('.');
    final int intPart = int.tryParse(parts[0]) ?? 0;
    final String trimmedDec = parts[1].replaceFirst(RegExp(r'0+$'), '');
    final String grouped = _indianGrouping.format(intPart);
    return trimmedDec.isEmpty ? grouped : '$grouped.$trimmedDec';
  }

  /// Parses a user-entered formatted currency string (commas allowed) into double.
  static double? parseAmount(String input) {
    final String cleaned = input.replaceAll(',', '').replaceAll('₹', '').trim();
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  /// Returns a storage key in `yyyy-MM-dd` format.
  static String dayKey(DateTime date) => _dayKeyFormat.format(date);

  /// Returns a storage key in `yyyy-MM` format.
  static String monthKey(DateTime date) => _monthKeyFormat.format(date);

  /// Extracts `yyyy-MM` from a `yyyy-MM-dd` day key.
  static String monthKeyFromDayKey(String dateKey) {
    if (dateKey.length >= 7) {
      return dateKey.substring(0, 7);
    }
    return monthKey(DateTime.now());
  }

  /// Parses a `yyyy-MM-dd` key into a local [DateTime], or null if invalid.
  static DateTime? parseDayKey(String key) {
    try {
      return _dayKeyFormat.parseStrict(key);
    } catch (_) {
      return null;
    }
  }

  /// Parses a `yyyy-MM` key into a local [DateTime] on the 1st of that month.
  static DateTime? parseMonthKey(String key) {
    try {
      return _monthKeyFormat.parseStrict(key);
    } catch (_) {
      return null;
    }
  }

  /// Full weekday name (e.g. `Thursday`).
  static String dayName(DateTime date) => _fullDayNameFormat.format(date);

  /// Abbreviated weekday name (e.g. `Thu`).
  static String shortDayName(DateTime date) => _shortDayNameFormat.format(date);

  /// Full date label (e.g. `3 Dec 2026`).
  static String dayMonthYear(DateTime date) => _dayMonthYearFormat.format(date);

  /// Friendly label (`Today`, `Yesterday`, or `Thu, 3 Dec`).
  static String friendlyDay(DateTime date) {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime target = DateTime(date.year, date.month, date.day);
    final int diff = today.difference(target).inDays;

    if (diff == 0) {
      return 'Today';
    }
    if (diff == 1) {
      return 'Yesterday';
    }
    return _shortDateFormat.format(target);
  }

  /// Friendly month title (e.g. `December 2026`).
  static String monthLabel(DateTime date) => _monthYearFormat.format(date);

  /// Friendly month title from a `yyyy-MM` key.
  static String monthLabelFromKey(String key) {
    final DateTime? parsed = parseMonthKey(key);
    if (parsed == null) {
      return key;
    }
    return monthLabel(parsed);
  }

  /// Compact 12-hour timestamp (e.g. `6:45 PM`).
  static String time(DateTime date) => _timeFormat.format(date);
}

/// Live Indian digit-grouping formatter for numeric currency text fields.
class IndianCurrencyInputFormatter extends TextInputFormatter {
  IndianCurrencyInputFormatter({this.maxIntegerDigits = 8});

  final int maxIntegerDigits;

  static final NumberFormat _grouping = NumberFormat.decimalPattern('en_IN');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String raw = newValue.text;
    if (raw.isEmpty) {
      return const TextEditingValue();
    }

    // Keep only digits and a single decimal point.
    final StringBuffer sanitized = StringBuffer();
    bool hasDot = false;
    int decimalCount = 0;
    int digitsBeforeCursor = 0;

    final int selectionEnd = newValue.selection.end.clamp(0, raw.length);
    for (int i = 0; i < raw.length; i++) {
      final String ch = raw[i];
      if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
        if (hasDot) {
          if (decimalCount < 2) {
            sanitized.write(ch);
            decimalCount++;
            if (i < selectionEnd) digitsBeforeCursor++;
          }
        } else {
          sanitized.write(ch);
          if (i < selectionEnd) digitsBeforeCursor++;
        }
      } else if (ch == '.' && !hasDot) {
        if (sanitized.isEmpty) {
          sanitized.write('0');
          if (i < selectionEnd) digitsBeforeCursor++;
        }
        sanitized.write('.');
        hasDot = true;
        if (i < selectionEnd) digitsBeforeCursor++;
      }
    }

    final String clean = sanitized.toString();
    if (clean.isEmpty) {
      return const TextEditingValue();
    }

    final List<String> parts = clean.split('.');
    String intStr = parts[0];
    if (intStr.length > maxIntegerDigits) {
      return oldValue;
    }

    // Strip leading zeros except single zero before decimal.
    if (intStr.length > 1) {
      intStr = intStr.replaceFirst(RegExp(r'^0+'), '');
      if (intStr.isEmpty) intStr = '0';
    }

    final int intVal = int.tryParse(intStr) ?? 0;
    final String formattedInt = _grouping.format(intVal);
    final String formatted =
        hasDot ? '$formattedInt.${parts.length > 1 ? parts[1] : ''}' : formattedInt;

    // Map cursor position based on non-comma character count before cursor.
    int cursorOffset = 0;
    int seenNonComma = 0;
    while (cursorOffset < formatted.length && seenNonComma < digitsBeforeCursor) {
      if (formatted[cursorOffset] != ',') {
        seenNonComma++;
      }
      cursorOffset++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: cursorOffset),
    );
  }
}
