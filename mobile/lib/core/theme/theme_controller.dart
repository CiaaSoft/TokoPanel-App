import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

const _key = 'theme.mode';

/// Mode tema tersimpan. Default gelap (identitas brand).
class ThemeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    _load();
    return ThemeMode.dark;
  }

  Future<void> _load() async {
    try {
      final prefs = await ref.read(sharedPrefsProvider.future);
      final saved = prefs.getString(_key);
      if (saved == 'light') state = ThemeMode.light;
      if (saved == 'dark') state = ThemeMode.dark;
      if (saved == 'system') state = ThemeMode.system;
    } catch (_) {
      // gunakan default
    }
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    try {
      final prefs = await ref.read(sharedPrefsProvider.future);
      await prefs.setString(_key, mode.name);
    } catch (_) {
      // gagal simpan: tema tetap berlaku untuk sesi ini
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeController, ThemeMode>(
  ThemeController.new,
);
