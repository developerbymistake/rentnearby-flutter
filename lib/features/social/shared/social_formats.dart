abstract final class SocialFormats {
  static const List<String> monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String monthName(int month) => month >= 1 && month <= 12 ? monthNames[month - 1] : '';

  static String dayMonth(DateTime t) {
    final d = t.toLocal();
    return '${d.day} ${monthName(d.month).substring(0, 3)}';
  }

  static String maskPhone(String phone) {
    final p = phone.trim();
    if (p.length <= 4) return p;
    return '${p.substring(0, 2)}${'x' * (p.length - 4)}${p.substring(p.length - 2)}';
  }

  static String shortName(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) return parts.first;
    return '${parts.first} ${parts.last.substring(0, 1).toUpperCase()}.';
  }
}
