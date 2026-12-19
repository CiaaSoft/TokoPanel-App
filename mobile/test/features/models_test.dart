import 'package:ciaatopup/features/auth/data/user_profile.dart';
import 'package:ciaatopup/features/servers/data/panel_order.dart';
import 'package:ciaatopup/features/store/data/plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UserProfile memakai whitelist field', () {
    final u = UserProfile.fromJson(<String, dynamic>{
      'id': 'u1',
      'name': 'Budi',
      'email': 'budi@mail.com',
      'balance': 15000,
      'role': 'user',
      'tier': 'RESELLER',
      'twofa_enabled': true,
      'wa_number': '62812',
      'wa_verified': true,
      'referral_code': 'ABC123',
      'created_at': '2026-12-01T01:02:03+00:00',
      'api_key': 'rahasia',
      'register_ip': '1.2.3.4',
    });
    expect(u.id, 'u1');
    expect(u.balance, 15000);
    expect(u.tier, 'reseller');
    expect(u.tierLabel, 'Reseller');
    expect(u.twofaEnabled, isTrue);
    expect(u.isAdmin, isFalse);
    expect(u.createdAt!.isUtc, isTrue);
  });

  test('UserProfile tahan data kosong', () {
    final u = UserProfile.fromJson(<String, dynamic>{});
    expect(u.name, '');
    expect(u.balance, 0);
    expect(u.tierLabel, 'Member');
  });

  test('Plan dengan flash sale dan stok', () {
    final p = Plan.fromJson(<String, dynamic>{
      'id': 'private-2gb',
      'type': 'private',
      'name': 'Private 2 GB',
      'ram': 2048,
      'disk': 3072,
      'cpu': 120,
      'days': 30,
      'price': 3000,
      'renew_price': 2500,
      'quota': 10,
      'quota_remaining': 0,
      'flash': <String, dynamic>{
        'id': 'f1',
        'name': 'Flash Jumat',
        'discount': 500,
        'sale_price': 2500,
        'ends_at': '2026-12-25T00:00:00+00:00',
        'remaining': 3,
      },
    });
    expect(p.displayPrice, 2500);
    expect(p.onSale, isTrue);
    expect(p.soldOut, isTrue);
    expect(p.renewPrice, 2500);
    expect(p.flash!.remaining, 3);
  });

  test('Plan tanpa flash memakai harga normal', () {
    final p = Plan.fromJson(<String, dynamic>{
      'id': 'a',
      'name': 'A',
      'price': 2000,
    });
    expect(p.displayPrice, 2000);
    expect(p.onSale, isFalse);
    expect(p.soldOut, isFalse);
    expect(p.days, 30);
  });

  test('PanelOrder: status, sisa hari, progress', () {
    final o = PanelOrder.fromJson(<String, dynamic>{
      'id': 'o1',
      'plan_snapshot': <String, dynamic>{'name': 'Private 1 GB'},
      'server_label': '',
      'panel_username': 'budi01',
      'status': 'active',
      'price': 2000,
      'days': 30,
      'vip': 2,
      'days_left': 15,
      'has_client_key': true,
    });
    expect(o.planName, 'Private 1 GB');
    expect(o.title, 'Private 1 GB');
    expect(o.isActive, isTrue);
    expect(o.remainingDays, 15);
    expect(o.progress, 0.5);
    expect(o.vip, 2);
    expect(o.hasClientKey, isTrue);
    expect(o.statusLabel, 'Aktif');
  });

  test('PanelOrder kedaluwarsa: progress tidak negatif', () {
    final o = PanelOrder.fromJson(<String, dynamic>{
      'id': 'o2',
      'status': 'suspended',
      'days': 30,
      'days_left': -3,
    });
    expect(o.progress, 0.0);
    expect(o.isSuspended, isTrue);
  });
}
