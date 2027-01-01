import 'package:flutter/material.dart';
import 'package:nepali_utils/nepali_utils.dart';

/// A Bikram Sambat (BS) calendar date picker widget for selecting Nepali dates.
///
/// Displays a month grid in Nepali calendar format. Dates are stored internally
/// as [DateTime] (AD/Gregorian) but displayed in BS format.
///
/// Usage:
/// ```dart
/// final picked = await showNepaliDatePicker(
///   context: context,
///   initialDate: DateTime.now(),
///   firstDate: DateTime(2020),
///   lastDate: DateTime(2035),
/// );
/// if (picked != null) {
///   setState(() => _workDate = picked);
/// }
/// ```
Future<DateTime?> showNepaliDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) async {
  return showDialog<DateTime>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _NepaliDatePickerDialog(
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    ),
  );
}

/// Nepali month names (Bikram Sambat).
const _nepaliMonthNames = [
  'बैशाख',
  'जेठ',
  'असार',
  'साउन',
  'भदौ',
  'असोज',
  'कार्तिक',
  'मंसिर',
  'पुष',
  'माघ',
  'फाल्गुन',
  'चैत',
];

/// Nepali day-of-week labels (starting Sunday).
const _nepaliWeekdays = ['आ', 'सो', 'मं', 'बु', 'बि', 'शु', 'श'];

/// Converts an integer to Nepali numeral characters.
String toNepaliNumeral(int n) {
  const nepaliDigits = ['०', '१', '२', '३', '४', '५', '६', '७', '८', '९'];
  return n.toString().split('').map((d) => nepaliDigits[int.parse(d)]).join();
}

String _toNepaliNumeral(int n) => toNepaliNumeral(n);

/// Shows a date range picker dialog using the Nepali Bikram Sambat (BS) calendar.
///
/// Returns a [DateTimeRange] in Gregorian (AD) with start at 00:00:00 and end at 23:59:59.
Future<DateTimeRange?> showNepaliDateRangePicker({
  required BuildContext context,
  DateTimeRange? initialDateRange,
  required DateTime firstDate,
  required DateTime lastDate,
}) async {
  return showDialog<DateTimeRange>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _NepaliDateRangePickerDialog(
      initialDateRange: initialDateRange,
      firstDate: firstDate,
      lastDate: lastDate,
    ),
  );
}

class _NepaliDateRangePickerDialog extends StatefulWidget {
  final DateTimeRange? initialDateRange;
  final DateTime firstDate;
  final DateTime lastDate;

  const _NepaliDateRangePickerDialog({
    this.initialDateRange,
    required this.firstDate,
    required this.lastDate,
  });

  @override
  State<_NepaliDateRangePickerDialog> createState() =>
      _NepaliDateRangePickerDialogState();
}

class _NepaliDateRangePickerDialogState
    extends State<_NepaliDateRangePickerDialog> {
  late NepaliDateTime _displayedMonth;
  NepaliDateTime? _startDate;
  NepaliDateTime? _endDate;

  @override
  void initState() {
    super.initState();
    if (widget.initialDateRange != null) {
      _startDate = widget.initialDateRange!.start.toNepaliDateTime();
      _endDate = widget.initialDateRange!.end.toNepaliDateTime();
      _displayedMonth = _startDate!;
    } else {
      final now = NepaliDateTime.now();
      _displayedMonth = NepaliDateTime(now.year, now.month, 1);
    }
  }

  void _previousMonth() {
    setState(() {
      int year = _displayedMonth.year;
      int month = _displayedMonth.month - 1;
      if (month < 1) {
        month = 12;
        year--;
      }
      _displayedMonth = NepaliDateTime(year, month, 1);
    });
  }

  void _nextMonth() {
    setState(() {
      int year = _displayedMonth.year;
      int month = _displayedMonth.month + 1;
      if (month > 12) {
        month = 1;
        year++;
      }
      _displayedMonth = NepaliDateTime(year, month, 1);
    });
  }

  DateTime? _toAD(NepaliDateTime nepali) {
    try {
      final ad = nepali.toDateTime();
      if (ad.isBefore(widget.firstDate) || ad.isAfter(widget.lastDate)) {
        return null;
      }
      return ad;
    } catch (_) {
      return null;
    }
  }

  bool _isSameDay(NepaliDateTime a, NepaliDateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _isInRange(NepaliDateTime day) {
    if (_startDate == null || _endDate == null) return false;
    final afterStart = day.isAfter(_startDate!) || _isSameDay(day, _startDate!);
    final beforeEnd = day.isBefore(_endDate!) || _isSameDay(day, _endDate!);
    return afterStart && beforeEnd;
  }

  void _onDayTapped(NepaliDateTime nepaliDay) {
    setState(() {
      if (_startDate == null) {
        _startDate = nepaliDay;
        _endDate = null;
      } else if (_endDate == null) {
        if (nepaliDay.isBefore(_startDate!)) {
          _startDate = nepaliDay;
        } else {
          _endDate = nepaliDay;
        }
      } else {
        // Both were selected, start fresh selection
        _startDate = nepaliDay;
        _endDate = null;
      }
    });
  }

  void _confirmSelection() {
    if (_startDate == null) return;
    final effectiveEnd = _endDate ?? _startDate!;

    final startAd = _startDate!.toDateTime();
    final endAd = effectiveEnd.toDateTime();

    final normalizedStart = DateTime(
      startAd.year,
      startAd.month,
      startAd.day,
      0,
      0,
      0,
    );
    final normalizedEnd = DateTime(
      endAd.year,
      endAd.month,
      endAd.day,
      23,
      59,
      59,
      999,
    );

    Navigator.of(context).pop(
      DateTimeRange(start: normalizedStart, end: normalizedEnd),
    );
  }

  String _formatBsDate(NepaliDateTime d) {
    return '${_toNepaliNumeral(d.year)}/${_toNepaliNumeral(d.month).padLeft(2, '०')}/${_toNepaliNumeral(d.day).padLeft(2, '०')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final firstDayOfMonth = NepaliDateTime(
      _displayedMonth.year,
      _displayedMonth.month,
      1,
    );
    final firstDayAD = firstDayOfMonth.toDateTime();
    final firstWeekday = firstDayAD.weekday % 7;
    final int daysInMonth = _displayedMonth.totalDays;

    String rangeSummaryText;
    if (_startDate != null && _endDate != null) {
      rangeSummaryText =
          '${_formatBsDate(_startDate!)}  देखि  ${_formatBsDate(_endDate!)}';
    } else if (_startDate != null) {
      rangeSummaryText =
          '${_formatBsDate(_startDate!)}  देखि ... (अन्त्य मिति छान्नुहोस्)';
    } else {
      rangeSummaryText = 'सुरु र अन्त्य मिति छान्नुहोस् (वि.सं.)';
    }

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: Range Preview
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'छनोट गरिएको अवधि (वि.सं.)',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    rangeSummaryText,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Month Navigation
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _previousMonth,
                  tooltip: 'अघिल्लो महिना',
                ),
                Column(
                  children: [
                    Text(
                      _nepaliMonthNames[_displayedMonth.month - 1],
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _toNepaliNumeral(_displayedMonth.year),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _nextMonth,
                  tooltip: 'अर्को महिना',
                ),
              ],
            ),

            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 4),

            // Weekday labels
            Row(
              children: _nepaliWeekdays
                  .map(
                    (d) => Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 4),

            // Month Grid
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 1.0,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              itemCount: firstWeekday + daysInMonth,
              itemBuilder: (context, index) {
                if (index < firstWeekday) {
                  return const SizedBox.shrink();
                }
                final day = index - firstWeekday + 1;
                final nepaliDay = NepaliDateTime(
                  _displayedMonth.year,
                  _displayedMonth.month,
                  day,
                );
                final adDate = _toAD(nepaliDay);
                final isInRange = adDate != null;

                final isStart =
                    _startDate != null && _isSameDay(nepaliDay, _startDate!);
                final isEnd =
                    _endDate != null && _isSameDay(nepaliDay, _endDate!);
                final isBetween = _isInRange(nepaliDay);

                BoxDecoration? decoration;
                if (isStart || isEnd) {
                  decoration = BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.primary,
                  );
                } else if (isBetween) {
                  decoration = BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.primaryContainer.withValues(alpha: 0.6),
                  );
                }

                Color textColor;
                FontWeight fontWeight = FontWeight.normal;
                if (isStart || isEnd) {
                  textColor = colorScheme.onPrimary;
                  fontWeight = FontWeight.bold;
                } else if (isBetween) {
                  textColor = colorScheme.onPrimaryContainer;
                  fontWeight = FontWeight.bold;
                } else if (isInRange) {
                  textColor = colorScheme.onSurface;
                } else {
                  textColor = colorScheme.onSurface.withValues(alpha: 0.3);
                }

                return GestureDetector(
                  onTap: isInRange ? () => _onDayTapped(nepaliDay) : null,
                  child: Container(
                    decoration: decoration,
                    child: Center(
                      child: Text(
                        _toNepaliNumeral(day),
                        style: TextStyle(
                          fontWeight: fontWeight,
                          fontSize: 13,
                          color: textColor,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 16),

            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(null),
                  child: const Text('रद्द गर्नुस्'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _startDate != null ? _confirmSelection : null,
                  child: const Text('पुष्टि गर्नुस्'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NepaliDatePickerDialog extends StatefulWidget {
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  const _NepaliDatePickerDialog({
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  @override
  State<_NepaliDatePickerDialog> createState() =>
      _NepaliDatePickerDialogState();
}

class _NepaliDatePickerDialogState extends State<_NepaliDatePickerDialog> {
  late NepaliDateTime _displayedMonth;
  late NepaliDateTime _selectedNepali;

  @override
  void initState() {
    super.initState();
    // Convert initial AD date to BS
    _selectedNepali = widget.initialDate.toNepaliDateTime();
    _displayedMonth = _selectedNepali;
  }

  void _previousMonth() {
    setState(() {
      int year = _displayedMonth.year;
      int month = _displayedMonth.month - 1;
      if (month < 1) {
        month = 12;
        year--;
      }
      _displayedMonth = NepaliDateTime(year, month, 1);
    });
  }

  void _nextMonth() {
    setState(() {
      int year = _displayedMonth.year;
      int month = _displayedMonth.month + 1;
      if (month > 12) {
        month = 1;
        year++;
      }
      _displayedMonth = NepaliDateTime(year, month, 1);
    });
  }

  /// Returns the AD DateTime for a given BS date if it's within allowed range.
  DateTime? _toAD(NepaliDateTime nepali) {
    try {
      final ad = nepali.toDateTime();
      if (ad.isBefore(widget.firstDate) || ad.isAfter(widget.lastDate)) {
        return null;
      }
      return ad;
    } catch (_) {
      return null;
    }
  }

  bool _isSelected(int day) {
    return _displayedMonth.year == _selectedNepali.year &&
        _displayedMonth.month == _selectedNepali.month &&
        day == _selectedNepali.day;
  }

  bool _isToday(int day) {
    final today = NepaliDateTime.now();
    return _displayedMonth.year == today.year &&
        _displayedMonth.month == today.month &&
        day == today.day;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Calculate first weekday of displayed month (0 = Sunday)
    final firstDayOfMonth = NepaliDateTime(
      _displayedMonth.year,
      _displayedMonth.month,
      1,
    );
    final firstDayAD = firstDayOfMonth.toDateTime();
    final firstWeekday =
        firstDayAD.weekday % 7; // Convert Mon=1..Sun=7 to Sun=0..Sat=6

    // Get days in month
    final int daysInMonth = _displayedMonth.totalDays;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header: Month / Year navigation
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _previousMonth,
                  tooltip: 'अघिल्लो महिना',
                ),
                Column(
                  children: [
                    Text(
                      _nepaliMonthNames[_displayedMonth.month - 1],
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _toNepaliNumeral(_displayedMonth.year),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _nextMonth,
                  tooltip: 'अर्को महिना',
                ),
              ],
            ),

            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 4),

            // Day-of-week headers
            Row(
              children: _nepaliWeekdays
                  .map(
                    (d) => Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 4),

            // Calendar grid
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                childAspectRatio: 1.0,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              itemCount: firstWeekday + daysInMonth,
              itemBuilder: (context, index) {
                if (index < firstWeekday) {
                  return const SizedBox.shrink();
                }
                final day = index - firstWeekday + 1;
                final nepaliDay = NepaliDateTime(
                  _displayedMonth.year,
                  _displayedMonth.month,
                  day,
                );
                final adDate = _toAD(nepaliDay);
                final isInRange = adDate != null;
                final isSelectedDay = _isSelected(day);
                final isTodayDay = _isToday(day);

                return GestureDetector(
                  onTap: isInRange
                      ? () {
                          setState(() {
                            _selectedNepali = nepaliDay;
                          });
                          Navigator.of(context).pop(adDate);
                        }
                      : null,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelectedDay
                          ? colorScheme.primary
                          : isTodayDay
                          ? colorScheme.primaryContainer
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        _toNepaliNumeral(day),
                        style: TextStyle(
                          fontWeight: isSelectedDay || isTodayDay
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontSize: 13,
                          color: isSelectedDay
                              ? colorScheme.onPrimary
                              : isTodayDay
                              ? colorScheme.onPrimaryContainer
                              : isInRange
                              ? colorScheme.onSurface
                              : colorScheme.onSurface.withValues(alpha: 0.3),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 12),

            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('रद्द गर्नुस्'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
