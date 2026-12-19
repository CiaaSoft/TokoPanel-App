/// Format tampilan (Rupiah, tanggal WIB, spesifikasi). Tanpa dependensi.

String formatRupiah(num value) {
  final n = value.round();
  final digits = n.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final fromEnd = digits.length - i;
    buf.write(digits[i]);
    if (fromEnd > 1 && fromEnd % 3 == 1) buf.write('.');
  }
  return '${n < 0 ? '-' : ''}Rp$buf';
}

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

DateTime toWib(DateTime d) => d.toUtc().add(const Duration(hours: 7));

String _two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime d) {
  final w = toWib(d);
  return '${w.day} ${_months[w.month - 1]} ${w.year}';
}

String formatDateTime(DateTime d) {
  final w = toWib(d);
  return '${formatDate(d)}, ${_two(w.hour)}.${_two(w.minute)} WIB';
}

/// RAM/disk dari backend dalam MB.
String formatMemory(int mb) {
  if (mb <= 0) return 'Tanpa batas';
  if (mb % 1024 == 0) return '${mb ~/ 1024} GB';
  if (mb >= 1024) return '${(mb / 1024).toStringAsFixed(1)} GB';
  return '$mb MB';
}

String formatCpu(int percent) => percent <= 0 ? 'Tanpa batas' : '$percent%';

String relativeDays(int days) {
  if (days < 0) return 'Kedaluwarsa ${-days} hari lalu';
  if (days == 0) return 'Berakhir hari ini';
  return '$days hari lagi';
}

String initials(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}
