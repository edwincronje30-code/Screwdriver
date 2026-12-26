const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// e.g. 12 Jan 2027 (no intl dependency needed).
String formatDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// Whole days from now until [date], floored at 0; null-safe display helper.
int daysRemaining(DateTime date, DateTime now) {
  final diff = date.difference(now).inDays;
  return diff < 0 ? 0 : diff;
}

String locationLabel(String province, String city, String suburb) {
  if (suburb.isEmpty) return '$city, $province';
  return '$suburb, $city • $province';
}
