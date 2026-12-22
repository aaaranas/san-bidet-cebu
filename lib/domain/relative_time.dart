const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String formatDate(DateTime d) {
  final l = d.toLocal();
  return '${_months[l.month - 1]} ${l.day}, ${l.year}';
}

/// "today", "3 days ago", "2 months ago".
String timeAgo(DateTime then, DateTime now) {
  final days = now.difference(then).inDays;
  String ago(int n, String unit) => '$n $unit${n == 1 ? '' : 's'} ago';
  if (days < 1) return 'today';
  if (days < 7) return ago(days, 'day');
  if (days < 30) return ago(days ~/ 7, 'week');
  if (days < 365) return ago(days ~/ 30, 'month');
  return ago(days ~/ 365, 'year');
}
