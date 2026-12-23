import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/offline/offline_store.dart';

class FinanceCategoryItem {
  final String name;
  final String? iconKey;
  final String? color;
  final bool isCustom;
  final bool hidden;

  const FinanceCategoryItem({
    required this.name,
    this.iconKey,
    this.color,
    this.isCustom = false,
    this.hidden = false,
  });

  factory FinanceCategoryItem.fromJson(Map<String, dynamic> json) {
    return FinanceCategoryItem(
      name: json['name']?.toString() ?? '',
      iconKey: json['iconKey']?.toString(),
      color: json['color']?.toString(),
      isCustom: json['isCustom'] as bool? ?? false,
      hidden: json['hidden'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        if (iconKey != null) 'iconKey': iconKey,
        if (color != null) 'color': color,
        'isCustom': isCustom,
        'hidden': hidden,
      };
}

class CategoryVisualStyle {
  final IconData icon;
  final Color color;
  final Color lightBg;
  final Color darkBg;
  final Color borderColor;

  const CategoryVisualStyle({
    required this.icon,
    required this.color,
    required this.lightBg,
    required this.darkBg,
    required this.borderColor,
  });

  LinearGradient get gradient => FinanceCategoryUtils.dynamicGradient(color);

  LinearGradient softGradient(bool isDark) =>
      FinanceCategoryUtils.dynamicSoftGradient(color, isDark: isDark);
}

class AccountChipVisualStyle {
  final IconData icon;
  final String label;
  final Color color;
  final Color bgColor;
  final Color borderColor;

  const AccountChipVisualStyle({
    required this.icon,
    required this.label,
    required this.color,
    required this.bgColor,
    required this.borderColor,
  });
}

class FinanceCategoryUtils {
  static const String _storageKeyPrefix = 'lifesolver_finance_categories_v1';
  static const _storage = FlutterSecureStorage();
  static String? _loadedUserId;

  static String _scope(String? userId) {
    final resolved = (userId ?? OfflineStore.ownerUserId)?.trim();
    return (resolved != null && resolved.isNotEmpty) ? resolved : 'anon';
  }

  static String _keyFor(String userId) => '${_storageKeyPrefix}_$userId';

  static void reset() {
    _cache = {};
    _loaded = false;
    _loadedUserId = null;
  }

  static const List<String> defaultCategories = [
    'Shopping',
    'Food & Dining',
    'Snacks & Coffee',
    'Beauty & Health',
    'Pets',
    'Home & Rent',
    'Utilities & Bills',
    'Subscriptions & Software',
    'Travel & Transport',
    'Entertainment',
    'Investments',
    'Salary / Wages',
    'Freelance / Client',
    'Gift',
    'Donate & Charity',
    'Miscellaneous',
  ];

  static const List<String> categoryColorPresets = [
    '#f43f5e',
    '#f97316',
    '#f59e0b',
    '#10b981',
    '#14b8a6',
    '#06b6d4',
    '#3b82f6',
    '#6366f1',
    '#8b5cf6',
    '#ec4899',
  ];

  static final Map<String, IconData> categoryIconMap = {
    'Tag': LucideIcons.tag,
    'ShoppingBag': LucideIcons.shoppingBag,
    'Utensils': LucideIcons.utensils,
    'Coffee': LucideIcons.coffee,
    'Heart': LucideIcons.heart,
    'TrendingUp': LucideIcons.trendingUp,
    'Gift': LucideIcons.gift,
    'HeartHandshake': LucideIcons.heartHandshake,
    'Home': LucideIcons.home,
    'Tv': LucideIcons.tv,
    'Zap': LucideIcons.zap,
    'Plane': LucideIcons.plane,
    'Briefcase': LucideIcons.briefcase,
    'DollarSign': LucideIcons.dollarSign,
    'BookOpen': LucideIcons.bookOpen,
    'Car': LucideIcons.car,
    'Stethoscope': LucideIcons.stethoscope,
    'Gamepad2': LucideIcons.gamepad2,
    'Music': LucideIcons.music,
    'Dumbbell': LucideIcons.dumbbell,
  };

  static Map<String, FinanceCategoryItem> _cache = {};
  static bool _loaded = false;

  static Future<Map<String, FinanceCategoryItem>> loadOverrides({String? userId}) async {
    final activeUser = _scope(userId);
    if (_loaded && _loadedUserId == activeUser) return _cache;
    if (_loadedUserId != null && _loadedUserId != activeUser) {
      reset();
    }
    _loadedUserId = activeUser;
    try {
      final raw = await _storage.read(key: _keyFor(activeUser));
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _cache = decoded.map(
          (k, v) => MapEntry(
            k.toLowerCase(),
            FinanceCategoryItem.fromJson(v as Map<String, dynamic>),
          ),
        );
      }
    } catch (_) {}
    _loaded = true;
    return _cache;
  }

  static Future<void> _saveOverrides() async {
    try {
      final activeUser = _scope(_loadedUserId);
      final map = _cache.map((k, v) => MapEntry(k, v.toJson()));
      await _storage.write(key: _keyFor(activeUser), value: jsonEncode(map));
    } catch (_) {}
  }

  static FinanceCategoryItem? getCustomOverride(String categoryName) {
    return _cache[categoryName.trim().toLowerCase()];
  }

  static List<FinanceCategoryItem> getStoredCategories([List<String> extraNames = const []]) {
    final map = <String, FinanceCategoryItem>{};
    for (final item in _cache.values) {
      if (item.hidden) continue;
      map[item.name.trim().toLowerCase()] = item;
    }
    for (final def in defaultCategories) {
      final key = def.toLowerCase();
      final ov = _cache[key];
      if (ov?.hidden == true) continue;
      map.putIfAbsent(
        key,
        () => ov ?? FinanceCategoryItem(name: def, isCustom: false),
      );
    }
    for (final raw in extraNames) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final key = trimmed.toLowerCase();
      if (_cache[key]?.hidden == true) continue;
      map.putIfAbsent(key, () => FinanceCategoryItem(name: trimmed, isCustom: false));
    }
    return map.values.toList();
  }

  static Future<void> createCategoryMeta({
    required String name,
    required String iconKey,
    required String color,
  }) async {
    await loadOverrides();
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _cache[trimmed.toLowerCase()] = FinanceCategoryItem(
      name: trimmed,
      iconKey: iconKey,
      color: color,
      isCustom: true,
      hidden: false,
    );
    await _saveOverrides();
  }

  static Future<void> updateCategoryMeta({
    required String oldName,
    required String newName,
    required String iconKey,
    required String color,
  }) async {
    await loadOverrides();
    final oldKey = oldName.trim().toLowerCase();
    final trimmedNew = newName.trim();
    if (trimmedNew.isEmpty) return;
    final newKey = trimmedNew.toLowerCase();
    final isDefaultOld = defaultCategories.any((c) => c.toLowerCase() == oldKey);
    if (oldKey != newKey) {
      if (isDefaultOld) {
        _cache[oldKey] = FinanceCategoryItem(name: oldName, hidden: true);
      } else {
        _cache.remove(oldKey);
      }
    }
    _cache[newKey] = FinanceCategoryItem(
      name: trimmedNew,
      iconKey: iconKey,
      color: color,
      isCustom: !defaultCategories.any((c) => c.toLowerCase() == newKey),
      hidden: false,
    );
    await _saveOverrides();
  }

  static Future<void> deleteCategoryMeta(String name) async {
    await loadOverrides();
    final key = name.trim().toLowerCase();
    final isDefault = defaultCategories.any((c) => c.toLowerCase() == key);
    if (isDefault) {
      _cache[key] = FinanceCategoryItem(name: name, hidden: true);
    } else {
      _cache.remove(key);
    }
    await _saveOverrides();
  }

  static Color parseColor(String hexStr, [Color fallback = const Color(0xFF8B5CF6)]) {
    try {
      final hex = hexStr.replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return fallback;
    }
  }

  /// Dynamic harmonious gradient derived from any base accent color.
  static LinearGradient dynamicGradient(Color base) {
    final hsl = HSLColor.fromColor(base);
    if (hsl.saturation < 0.08) {
      return LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [base, base.withValues(alpha: 0.65)],
      );
    }
    final double h = hsl.hue;
    final double shift = (h >= 75 && h <= 185)
        ? 24.0
        : (h >= 335 || h <= 17)
            ? 24.0
            : (h >= 18 && h <= 55)
                ? 18.0
                : (h >= 295 && h < 335)
                    ? -26.0
                    : (h >= 186 && h <= 294)
                        ? 22.0
                        : -20.0;
    final Color start = HSLColor.fromAHSL(
      1.0,
      h,
      (hsl.saturation * 0.96).clamp(0.45, 0.94),
      (hsl.lightness * 1.08).clamp(0.48, 0.66),
    ).toColor();
    final Color end = HSLColor.fromAHSL(
      1.0,
      (h + shift) % 360.0,
      (hsl.saturation * 0.92).clamp(0.42, 0.92),
      (hsl.lightness * 0.88).clamp(0.38, 0.56),
    ).toColor();
    return LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [start, end],
    );
  }

  static LinearGradient dynamicSoftGradient(Color base, {required bool isDark}) {
    final hsl = HSLColor.fromColor(base);
    final double shift = (hsl.hue >= 295 || hsl.hue <= 24) ? -26.0 : 24.0;
    final Color secondary = hsl.saturation < 0.08
        ? base
        : HSLColor.fromAHSL(
            1.0,
            (hsl.hue + shift) % 360.0,
            hsl.saturation,
            hsl.lightness,
          ).toColor();
    final double a1 = isDark ? 0.24 : 0.16;
    final double a2 = isDark ? 0.10 : 0.07;
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        base.withValues(alpha: a1),
        secondary.withValues(alpha: a2),
      ],
    );
  }

  /// Exact port of Web `getCategoryStyle(categoryName)` from `LedgerTable.tsx`.
  static CategoryVisualStyle getCategoryStyle(String categoryName) {
    final override = getCustomOverride(categoryName);
    if (override != null && override.hidden != true && (override.color != null || override.iconKey != null)) {
      final col = parseColor(override.color ?? '#8b5cf6');
      return CategoryVisualStyle(
        icon: categoryIconMap[override.iconKey ?? 'Tag'] ?? LucideIcons.tag,
        color: col,
        lightBg: col.withValues(alpha: 0.14),
        darkBg: col.withValues(alpha: 0.18),
        borderColor: col.withValues(alpha: 0.25),
      );
    }

    final cat = categoryName.toLowerCase();
    CategoryVisualStyle make(IconData icon, Color c) => CategoryVisualStyle(
          icon: icon,
          color: c,
          lightBg: c.withValues(alpha: 0.14),
          darkBg: c.withValues(alpha: 0.18),
          borderColor: c.withValues(alpha: 0.25),
        );

    if (cat.contains('shop') || cat.contains('store') || cat.contains('cloth') || cat.contains('mall') || cat.contains('beauty')) {
      return make(LucideIcons.shoppingBag, const Color(0xFFF43F5E));
    }
    if (cat.contains('food') || cat.contains('dine') || cat.contains('dining') || cat.contains('grocer') || cat.contains('restaurant') || cat.contains('supermarket')) {
      return make(LucideIcons.utensils, const Color(0xFFF97316));
    }
    if (cat.contains('snack') || cat.contains('coffee') || cat.contains('cafe') || cat.contains('tea') || cat.contains('drink')) {
      return make(LucideIcons.coffee, const Color(0xFFF59E0B));
    }
    if (cat.contains('pet') || cat.contains('dog') || cat.contains('cat') || cat.contains('vet')) {
      return make(LucideIcons.heart, const Color(0xFFEAB308));
    }
    if (cat.contains('invest') || cat.contains('dividend') || cat.contains('stock') || cat.contains('crypto') || cat.contains('asset') || cat.contains('capital')) {
      return make(LucideIcons.trendingUp, const Color(0xFF10B981));
    }
    if (cat.contains('gift') || cat.contains('present') || cat.contains('birthday')) {
      return make(LucideIcons.gift, const Color(0xFFEC4899));
    }
    if (cat.contains('donate') || cat.contains('charity') || cat.contains('zakat') || cat.contains('help')) {
      return make(LucideIcons.heartHandshake, const Color(0xFFD946EF));
    }
    if (cat.contains('home') || cat.contains('rent') || cat.contains('house') || cat.contains('living') || cat.contains('mortgage')) {
      return make(LucideIcons.home, const Color(0xFF3B82F6));
    }
    if (cat.contains('sub') || cat.contains('soft') || cat.contains('saas') || cat.contains('netflix') || cat.contains('spotify') || cat.contains('entertain') || cat.contains('movie') || cat.contains('stream') || cat.contains('game') || cat.contains('fun')) {
      return make(LucideIcons.tv, const Color(0xFF8B5CF6));
    }
    if (cat.contains('util') || cat.contains('elect') || cat.contains('water') || cat.contains('gas') || cat.contains('bill') || cat.contains('internet')) {
      return make(LucideIcons.zap, const Color(0xFF06B6D4));
    }
    if (cat.contains('travel') || cat.contains('trans') || cat.contains('flight') || cat.contains('uber') || cat.contains('taxi') || cat.contains('fuel') || cat.contains('car')) {
      return make(LucideIcons.plane, const Color(0xFF6366F1));
    }
    if (cat.contains('free') || cat.contains('client') || cat.contains('project') || cat.contains('contract')) {
      return make(LucideIcons.briefcase, const Color(0xFF14B8A6));
    }
    if (cat.contains('salar') || cat.contains('wage') || cat.contains('payroll') || cat.contains('job')) {
      return make(LucideIcons.dollarSign, const Color(0xFF10B981));
    }
    return make(LucideIcons.tag, const Color(0xFFA1A1AA));
  }

  /// Exact port of Web `getAccountChipStyle(accountName)` from `LedgerTable.tsx`.
  static AccountChipVisualStyle getAccountChipStyle(String? accountName) {
    final name = (accountName ?? 'Cash Wallet').trim();
    final low = name.toLowerCase();
    if (low.contains('bkash')) {
      const c = Color(0xFFEC4899);
      return AccountChipVisualStyle(
        icon: LucideIcons.smartphone,
        label: name,
        color: c,
        bgColor: c.withValues(alpha: 0.12),
        borderColor: c.withValues(alpha: 0.28),
      );
    }
    if (low.contains('paypal')) {
      const c = Color(0xFF0EA5E9);
      return AccountChipVisualStyle(
        icon: LucideIcons.creditCard,
        label: name,
        color: c,
        bgColor: c.withValues(alpha: 0.12),
        borderColor: c.withValues(alpha: 0.28),
      );
    }
    if (low.contains('cash')) {
      const c = Color(0xFF10B981);
      return AccountChipVisualStyle(
        icon: LucideIcons.banknote,
        label: name,
        color: c,
        bgColor: c.withValues(alpha: 0.12),
        borderColor: c.withValues(alpha: 0.28),
      );
    }
    if (low.contains('chase') || low.contains('bank') || low.contains('check') || low.contains('saving')) {
      const c = Color(0xFF8B5CF6);
      return AccountChipVisualStyle(
        icon: LucideIcons.landmark,
        label: name,
        color: c,
        bgColor: c.withValues(alpha: 0.12),
        borderColor: c.withValues(alpha: 0.28),
      );
    }
    const c = Color(0xFF71717A);
    return AccountChipVisualStyle(
      icon: LucideIcons.wallet,
      label: name,
      color: c,
      bgColor: c.withValues(alpha: 0.1),
      borderColor: c.withValues(alpha: 0.22),
    );
  }
}
