import 'package:ciaatopup/core/utils/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatRupiah', () {
    test('format ribuan dengan titik', () {
      expect(formatRupiah(0), 'Rp0');
      expect(formatRupiah(999), 'Rp999');
      expect(formatRupiah(2000), 'Rp2.000');
      expect(formatRupiah(12500), 'Rp12.500');
      expect(formatRupiah(1234567), 'Rp1.234.567');
    });

    test('nilai negatif', () {
      expect(formatRupiah(-5000), '-Rp5.000');
    });
  });

  group('formatMemory & formatCpu', () {
    test('MB ke GB', () {
      expect(formatMemory(1024), '1 GB');
      expect(formatMemory(10240), '10 GB');
      expect(formatMemory(1536), '1.5 GB');
      expect(formatMemory(512), '512 MB');
      expect(formatMemory(0), 'Tanpa batas');
    });

    test('cpu', () {
      expect(formatCpu(120), '120%');
      expect(formatCpu(0), 'Tanpa batas');
    });
  });

  group('tanggal WIB', () {
    test('UTC 20.00 menjadi 03.00 WIB hari berikutnya', () {
      final d = DateTime.utc(2026, 12, 19, 20, 0);
      expect(formatDate(d), '20 Des 2026');
      expect(formatDateTime(d), '20 Des 2026, 03.00 WIB');
    });
  });

  group('relativeDays & initials', () {
    test('relativeDays', () {
      expect(relativeDays(5), '5 hari lagi');
      expect(relativeDays(0), 'Berakhir hari ini');
      expect(relativeDays(-2), 'Kedaluwarsa 2 hari lalu');
    });

    test('initials', () {
      expect(initials('Budi Santoso'), 'BS');
      expect(initials('ciaa'), 'C');
      expect(initials('   '), '?');
    });
  });
}
