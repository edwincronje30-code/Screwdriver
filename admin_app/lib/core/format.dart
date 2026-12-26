const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// e.g. 12 Jan 2027 (no intl dependency needed).
String formatDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// e.g. 12 Jan 2027, 14:30.
String formatDateTime(DateTime date) {
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '${formatDate(date)}, $hour:$minute';
}

/// Exact human countdown to [deadline] from [now]:
///   future -> "18 days, 4 hrs left" / "5 hrs, 32 mins left"
///   past   -> "Expired 2 days ago"  / "Expired 3 hrs ago"
String countdownUntil(DateTime deadline, DateTime now) {
  final diff = deadline.difference(now);
  final abs = diff.abs();
  final days = abs.inDays;
  final hours = abs.inHours - days * 24;
  final mins = abs.inMinutes - abs.inHours * 60;

  String span;
  if (days > 0) {
    span = '$days day${days == 1 ? '' : 's'}'
        '${hours > 0 ? ', $hours hr${hours == 1 ? '' : 's'}' : ''}';
  } else if (hours > 0) {
    span = '$hours hr${hours == 1 ? '' : 's'}, $mins min${mins == 1 ? '' : 's'}';
  } else {
    span = '$mins min${mins == 1 ? '' : 's'}';
  }
  return diff.isNegative ? 'Expired $span ago' : '$span left';
}

/// ZAR amount display, e.g. R 1 250.00 (falls back to plain number).
String formatZar(num? amount) {
  if (amount == null) return '—';
  final fixed = amount.toStringAsFixed(2);
  final parts = fixed.split('.');
  final intPart = parts[0].replaceAll('-', '');
  final sign = amount < 0 ? '-' : '';
  final groups = <String>[];
  var rest = intPart;
  while (rest.length > 3) {
    groups.insert(0, rest.substring(rest.length - 3));
    rest = rest.substring(0, rest.length - 3);
  }
  groups.insert(0, rest);
  return 'R $sign${groups.join(' ')}.${parts.length > 1 ? parts[1] : '00'}';
}
