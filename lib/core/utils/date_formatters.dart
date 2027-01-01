import 'package:intl/intl.dart';
import 'package:nepali_utils/nepali_utils.dart';
import 'package:digital_khetala_hisab_kitab/core/services/app_settings_service.dart';

/// Formats dates safely according to user preferences and locale.
///
/// Follows documented decision: dates are stored as ISO 8601 (AD) DateTime.
/// When displaying in Nepali or BS context, safely formats with [nepali_utils]
/// while falling back to standard AD formatting if conversion fails.
class AppDateFormatter {
  AppDateFormatter._();

  static final DateFormat _isoFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _displayFormat = DateFormat('d MMM yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('d MMM yyyy, h:mm a');

  /// Formats date as ISO string (e.g. "2026-10-13").
  static String formatIso(DateTime date) => _isoFormat.format(date);

  /// Formats date for display in AD (e.g. "13 Oct 2026").
  static String formatDisplay(DateTime date) => _displayFormat.format(date);

  /// Formats date and time for display in AD (e.g. "13 Oct 2026, 8:30 AM").
  static String formatDateTime(DateTime date) => _dateTimeFormat.format(date);

  /// Formats date respecting the user's chosen [CalendarSystem] (BS vs AD).
  static String formatWithCalendar(
    DateTime date, {
    required CalendarSystem calendarSystem,
    required String languageCode,
  }) {
    if (calendarSystem == CalendarSystem.bs) {
      try {
        final nepaliDate = date.toNepaliDateTime();
        final lang = languageCode == 'ne' ? Language.nepali : Language.english;
        return NepaliDateFormat('y MMMM d', lang).format(nepaliDate);
      } catch (_) {
        return _displayFormat.format(date);
      }
    }
    return _displayFormat.format(date);
  }

  /// Formats date with optional Bikram Sambat (BS) calendar display.
  ///
  /// In Nepali mode, returns BS date string (e.g. "२०८३ असोज २७").
  /// In English mode, returns AD date string (e.g. "13 Oct 2026").
  static String formatLocalized(DateTime date, {required String languageCode}) {
    if (languageCode == 'ne') {
      try {
        final nepaliDate = date.toNepaliDateTime();
        return NepaliDateFormat('y MMMM d', Language.nepali).format(nepaliDate);
      } catch (_) {
        // Safe fallback to AD format if outside supported BS range
        return _displayFormat.format(date);
      }
    }
    return _displayFormat.format(date);
  }

  /// Returns dual display with both AD and BS dates for receipts and summaries.
  static String formatDual(DateTime date) {
    final adStr = _displayFormat.format(date);
    try {
      final nepaliDate = date.toNepaliDateTime();
      final bsStr = NepaliDateFormat(
        'y MMMM d',
        Language.nepali,
      ).format(nepaliDate);
      return '$adStr ($bsStr)';
    } catch (_) {
      return adStr;
    }
  }
}
