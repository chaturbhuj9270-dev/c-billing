/// Birth-date selection order: year, then month, then day.
///
/// Date-only values. Never writes the customer ledger.
enum BirthDatePickerStep { year, month, day }

/// Earliest year shown when picking a customer birth date.
const int birthDateFirstYear = 1950;

DateTime birthDateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

int birthDateDaysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

class BirthDatePickerFlow {
  BirthDatePickerFlow({
    required DateTime firstDate,
    required DateTime lastDate,
    DateTime? initialDate,
  }) : firstDate = birthDateOnly(firstDate),
       lastDate = birthDateOnly(lastDate) {
    if (this.lastDate.isBefore(this.firstDate)) {
      throw ArgumentError('lastDate must be on or after firstDate');
    }
    final seed = initialDate == null ? null : birthDateOnly(initialDate);
    if (seed != null &&
        !seed.isBefore(this.firstDate) &&
        !seed.isAfter(this.lastDate)) {
      selectedYear = seed.year;
      selectedMonth = seed.month;
      selectedDay = seed.day;
    }
  }

  final DateTime firstDate;
  final DateTime lastDate;

  BirthDatePickerStep step = BirthDatePickerStep.year;
  int? selectedYear;
  int? selectedMonth;
  int? selectedDay;

  List<int> get years => [
    for (var year = firstDate.year; year <= lastDate.year; year++) year,
  ];

  int get focusYear {
    final selected = selectedYear;
    if (selected != null) return selected;
    final fallback = lastDate.year - 25;
    if (fallback < firstDate.year) return firstDate.year;
    if (fallback > lastDate.year) return lastDate.year;
    return fallback;
  }

  bool isYearEnabled(int year) =>
      year >= firstDate.year && year <= lastDate.year;

  bool isMonthEnabled(int month) {
    final year = selectedYear;
    if (year == null || month < 1 || month > 12) return false;
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month, birthDateDaysInMonth(year, month));
    return !end.isBefore(firstDate) && !start.isAfter(lastDate);
  }

  bool isDayEnabled(int day) {
    final year = selectedYear;
    final month = selectedMonth;
    if (year == null || month == null) return false;
    if (day < 1 || day > birthDateDaysInMonth(year, month)) return false;
    final date = DateTime(year, month, day);
    return !date.isBefore(firstDate) && !date.isAfter(lastDate);
  }

  void chooseYear(int year) {
    if (!isYearEnabled(year)) return;
    selectedYear = year;
    if (selectedMonth != null && !isMonthEnabled(selectedMonth!)) {
      selectedMonth = null;
      selectedDay = null;
    } else if (selectedDay != null &&
        selectedMonth != null &&
        !isDayEnabled(selectedDay!)) {
      selectedDay = null;
    }
    step = BirthDatePickerStep.month;
  }

  void chooseMonth(int month) {
    if (!isMonthEnabled(month)) return;
    selectedMonth = month;
    if (selectedDay != null && !isDayEnabled(selectedDay!)) {
      selectedDay = null;
    }
    step = BirthDatePickerStep.day;
  }

  DateTime? chooseDay(int day) {
    if (!isDayEnabled(day)) return null;
    selectedDay = day;
    return confirmedDate;
  }

  DateTime? get confirmedDate {
    final year = selectedYear;
    final month = selectedMonth;
    final day = selectedDay;
    if (year == null || month == null || day == null) return null;
    if (!isDayEnabled(day)) return null;
    return DateTime(year, month, day);
  }

  void showYears() => step = BirthDatePickerStep.year;

  void showMonths() {
    if (selectedYear != null) step = BirthDatePickerStep.month;
  }
}
