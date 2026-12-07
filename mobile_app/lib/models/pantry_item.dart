import 'food_guide.dart';

enum StorageZoneType {
  fridge,
  freezer,
  pantry;

  String get label {
    switch (this) {
      case StorageZoneType.fridge:
        return 'Ngăn mát';
      case StorageZoneType.freezer:
        return 'Ngăn đông';
      case StorageZoneType.pantry:
        return 'Tủ khô';
    }
  }

  static StorageZoneType fromStorageZoneText(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('ngăn đông') && !lower.contains('đông mềm')) {
      return StorageZoneType.freezer;
    }
    if (lower.contains('tủ khô') ||
        lower.contains('nhiệt độ phòng') ||
        lower.contains('khô ráo')) {
      return StorageZoneType.pantry;
    }
    return StorageZoneType.fridge;
  }

  static StorageZoneType fromName(String raw) {
    for (final z in StorageZoneType.values) {
      if (z.name == raw) return z;
    }
    return StorageZoneType.fridge;
  }
}

enum PantryItemStatus {
  active,
  consumed,
  discarded;

  static PantryItemStatus fromName(String raw) {
    for (final s in PantryItemStatus.values) {
      if (s.name == raw) return s;
    }
    return PantryItemStatus.active;
  }
}

enum FreshnessLevel {
  fresh,   // > 3 ngày
  soon,    // 1 - 3 ngày
  urgent,  // <= 0 ngày hoặc hôm nay
}

/// Phân tích chuỗi thời hạn tiếng Việt từ database (VD: "1 - 2 ngày", "2 - 3 tuần", "3 - 6 tháng")
int parseShelfLifeDays(String shelfLifeText) {
  final lower = shelfLifeText.toLowerCase();
  final matches = RegExp(r'\d+').allMatches(lower).toList();
  if (matches.isEmpty) return 3;

  // Lấy số lớn nhất trong khoảng (VD: "1 - 2 ngày" -> 2, "30 - 45 ngày" -> 45)
  final numbers = matches
      .map((m) => int.tryParse(m.group(0) ?? '') ?? 0)
      .where((n) => n > 0)
      .toList();
  if (numbers.isEmpty) return 3;
  final baseValue = numbers.last;

  if (lower.contains('tháng')) return baseValue * 30;
  if (lower.contains('tuần')) return baseValue * 7;
  if (lower.contains('năm')) return baseValue * 365;
  return baseValue;
}

int estimateFoodValueVnd(String category) {
  switch (category) {
    case 'Thịt cá':
      return 65000;
    case 'Sữa & Trứng':
      return 38000;
    case 'Rau củ':
      return 22000;
    case 'Đồ khô':
      return 35000;
    default:
      return 30000;
  }
}

class PantryItem {
  final String uid;
  final int foodId;
  final String foodName;
  final String category;
  final String? thumbnailUrl;
  final int methodId;
  final String methodLabel;
  final String storageZoneText;
  final StorageZoneType zoneType;
  final String shelfLifeText;
  final int totalShelfLifeDays;
  final DateTime addedAt;
  final DateTime expiresAt;
  final PantryItemStatus status;
  final int estimatedValueVnd;
  final String quantityNote;

  const PantryItem({
    required this.uid,
    required this.foodId,
    required this.foodName,
    required this.category,
    this.thumbnailUrl,
    required this.methodId,
    required this.methodLabel,
    required this.storageZoneText,
    required this.zoneType,
    required this.shelfLifeText,
    required this.totalShelfLifeDays,
    required this.addedAt,
    required this.expiresAt,
    this.status = PantryItemStatus.active,
    this.estimatedValueVnd = 35000,
    this.quantityNote = '1 phần',
  });

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final exp = DateTime(expiresAt.year, expiresAt.month, expiresAt.day);
    return exp.difference(today).inDays;
  }

  /// Tỷ lệ độ tươi còn lại (0.0 -> 1.0) cho thanh tiến trình phong cách NoWaste
  double get freshnessProgress {
    if (totalShelfLifeDays <= 0) return 0.0;
    if (daysRemaining <= 0) return 0.08;
    final ratio = daysRemaining / totalShelfLifeDays;
    return ratio.clamp(0.1, 1.0);
  }

  FreshnessLevel get freshnessLevel {
    if (daysRemaining <= 1) return FreshnessLevel.urgent;
    if (daysRemaining <= 3) return FreshnessLevel.soon;
    return FreshnessLevel.fresh;
  }

  String get remainingBadgeText {
    final d = daysRemaining;
    if (d < 0) return 'Quá hạn ${-d} ngày';
    if (d == 0) return 'Dùng trong hôm nay';
    if (d == 1) return 'Còn 1 ngày';
    if (d >= 30) {
      final months = (d / 30).floor();
      return 'Còn ~$months tháng';
    }
    return 'Còn $d ngày';
  }

  PantryItem copyWith({
    int? methodId,
    String? methodLabel,
    String? storageZoneText,
    StorageZoneType? zoneType,
    String? shelfLifeText,
    int? totalShelfLifeDays,
    DateTime? addedAt,
    DateTime? expiresAt,
    PantryItemStatus? status,
    String? quantityNote,
  }) {
    return PantryItem(
      uid: uid,
      foodId: foodId,
      foodName: foodName,
      category: category,
      thumbnailUrl: thumbnailUrl,
      methodId: methodId ?? this.methodId,
      methodLabel: methodLabel ?? this.methodLabel,
      storageZoneText: storageZoneText ?? this.storageZoneText,
      zoneType: zoneType ?? this.zoneType,
      shelfLifeText: shelfLifeText ?? this.shelfLifeText,
      totalShelfLifeDays: totalShelfLifeDays ?? this.totalShelfLifeDays,
      addedAt: addedAt ?? this.addedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      status: status ?? this.status,
      estimatedValueVnd: estimatedValueVnd,
      quantityNote: quantityNote ?? this.quantityNote,
    );
  }

  factory PantryItem.fromFoodGuide(
    FoodGuide guide, {
    PreservationMethod? method,
    StorageZoneType? overrideZone,
    DateTime? addedAt,
    String quantityNote = '1 phần',
  }) {
    final selectedMethod = method ?? guide.defaultMethod;
    final zoneText = selectedMethod?.storageZone ?? 'Ngăn mát (2°C - 4°C)';
    final zoneType =
        overrideZone ?? StorageZoneType.fromStorageZoneText(zoneText);
    final shelfText = selectedMethod?.shelfLifeText ?? '3 - 5 ngày';
    final totalDays = parseShelfLifeDays(shelfText);
    final start = addedAt ?? DateTime.now();

    return PantryItem(
      uid: '${guide.id}_${DateTime.now().microsecondsSinceEpoch}',
      foodId: guide.id,
      foodName: guide.name,
      category: guide.category,
      thumbnailUrl: guide.thumbnailUrl,
      methodId: selectedMethod?.id ?? 0,
      methodLabel: selectedMethod?.methodLabel ?? 'Bảo quản tiêu chuẩn',
      storageZoneText: zoneText,
      zoneType: zoneType,
      shelfLifeText: shelfText,
      totalShelfLifeDays: totalDays,
      addedAt: start,
      expiresAt: start.add(Duration(days: totalDays)),
      status: PantryItemStatus.active,
      estimatedValueVnd: estimateFoodValueVnd(guide.category),
      quantityNote: quantityNote,
    );
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'food_id': foodId,
        'food_name': foodName,
        'category': category,
        'thumbnail_url': thumbnailUrl,
        'method_id': methodId,
        'method_label': methodLabel,
        'storage_zone_text': storageZoneText,
        'zone_type': zoneType.name,
        'shelf_life_text': shelfLifeText,
        'total_shelf_life_days': totalShelfLifeDays,
        'added_at': addedAt.toIso8601String(),
        'expires_at': expiresAt.toIso8601String(),
        'status': status.name,
        'estimated_value_vnd': estimatedValueVnd,
        'quantity_note': quantityNote,
      };

  factory PantryItem.fromJson(Map<String, dynamic> json) {
    final added = DateTime.tryParse((json['added_at'] ?? '').toString()) ??
        DateTime.now();
    final expires = DateTime.tryParse((json['expires_at'] ?? '').toString()) ??
        added.add(const Duration(days: 3));
    return PantryItem(
      uid: (json['uid'] ?? '').toString(),
      foodId: (json['food_id'] as num?)?.toInt() ?? 0,
      foodName: (json['food_name'] ?? '').toString(),
      category: (json['category'] ?? 'Rau củ').toString(),
      thumbnailUrl: json['thumbnail_url']?.toString(),
      methodId: (json['method_id'] as num?)?.toInt() ?? 0,
      methodLabel: (json['method_label'] ?? 'Bảo quản tiêu chuẩn').toString(),
      storageZoneText: (json['storage_zone_text'] ?? 'Ngăn mát').toString(),
      zoneType:
          StorageZoneType.fromName((json['zone_type'] ?? 'fridge').toString()),
      shelfLifeText: (json['shelf_life_text'] ?? '3 ngày').toString(),
      totalShelfLifeDays:
          (json['total_shelf_life_days'] as num?)?.toInt() ?? 3,
      addedAt: added,
      expiresAt: expires,
      status:
          PantryItemStatus.fromName((json['status'] ?? 'active').toString()),
      estimatedValueVnd:
          (json['estimated_value_vnd'] as num?)?.toInt() ?? 35000,
      quantityNote: (json['quantity_note'] ?? '1 phần').toString(),
    );
  }
}
