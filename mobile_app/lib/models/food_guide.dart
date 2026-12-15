class MaterialSubstitute {
  final String material;
  final List<String> alternatives;

  const MaterialSubstitute({
    required this.material,
    required this.alternatives,
  });

  factory MaterialSubstitute.fromJson(Map<String, dynamic> json) {
    return MaterialSubstitute(
      material: (json['material'] ?? '').toString(),
      alternatives: List<String>.from(json['alternatives'] ?? const []),
    );
  }

  Map<String, dynamic> toJson() => {
    'material': material,
    'alternatives': alternatives,
  };
}

class PreservationStep {
  final int stepNumber;
  final String instruction;
  final String? imageUrl;
  final String? videoUrl;
  final String? whyNote;
  final List<MaterialSubstitute> substitutes;

  const PreservationStep({
    required this.stepNumber,
    required this.instruction,
    this.imageUrl,
    this.videoUrl,
    this.whyNote,
    this.substitutes = const [],
  });

  factory PreservationStep.fromJson(Map<String, dynamic> json) {
    final rawSubstitutes = (json['substitutes'] as List<dynamic>?) ?? const [];
    return PreservationStep(
      stepNumber: (json['step_number'] as num?)?.toInt() ?? 1,
      instruction: (json['instruction'] ?? '').toString(),
      imageUrl: json['image_url']?.toString(),
      videoUrl: json['video_url']?.toString(),
      whyNote: json['why_note']?.toString(),
      substitutes: rawSubstitutes
          .map(
            (item) => MaterialSubstitute.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'step_number': stepNumber,
    'instruction': instruction,
    'image_url': imageUrl,
    'video_url': videoUrl,
    'why_note': whyNote,
    'substitutes': substitutes.map((e) => e.toJson()).toList(),
  };
}

class PreservationMethod {
  final int id;
  final int foodId;
  final String methodLabel;
  final String storageZone;
  final String shelfLifeText;
  final bool isDefault;
  final List<PreservationStep> steps;

  const PreservationMethod({
    required this.id,
    required this.foodId,
    required this.methodLabel,
    required this.storageZone,
    required this.shelfLifeText,
    required this.isDefault,
    required this.steps,
  });

  bool get isFreezer =>
      (storageZone.toLowerCase().contains('ngăn đông') &&
          !storageZone.toLowerCase().contains('đông mềm')) ||
      methodLabel.toLowerCase().contains('ngăn đông');

  bool get isPantry {
    final z = storageZone.toLowerCase();
    return z.contains('tủ khô') ||
        z.contains('nhiệt độ phòng') ||
        z.contains('khô ráo');
  }

  factory PreservationMethod.fromJson(Map<String, dynamic> json) {
    final rawSteps = (json['steps'] as List<dynamic>?) ?? const [];
    return PreservationMethod(
      id: (json['id'] as num?)?.toInt() ?? 0,
      foodId: (json['food_id'] as num?)?.toInt() ?? 0,
      methodLabel: (json['method_label'] ?? 'Bảo quản tiêu chuẩn').toString(),
      storageZone: (json['storage_zone'] ?? 'Ngăn mát').toString(),
      shelfLifeText: (json['shelf_life_text'] ?? '2 - 3 ngày').toString(),
      isDefault: json['is_default'] == true,
      steps: rawSteps
          .map((e) => PreservationStep.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class FoodGuide {
  final int id;
  final String name;
  final String? aliases;
  final String category;
  final String? thumbnailUrl;
  final List<String> spoilageSigns;
  final String overnightOutPolicy;
  final List<PreservationMethod> methods;

  const FoodGuide({
    required this.id,
    required this.name,
    this.aliases,
    required this.category,
    this.thumbnailUrl,
    this.spoilageSigns = const [],
    this.overnightOutPolicy = 'check_storage',
    required this.methods,
  });

  PreservationMethod? get defaultMethod {
    if (methods.isEmpty) return null;
    return methods.firstWhere((m) => m.isDefault, orElse: () => methods.first);
  }

  PreservationMethod? get freezerMethod {
    for (final m in methods) {
      if (m.isFreezer) return m;
    }
    return null;
  }

  factory FoodGuide.fromJson(Map<String, dynamic> json) {
    final rawMethods = (json['methods'] as List<dynamic>?) ?? const [];
    final rawSpoilageSigns =
        (json['spoilage_signs'] as List<dynamic>?) ?? const [];
    return FoodGuide(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['name'] ?? '').toString(),
      aliases: json['aliases']?.toString(),
      category: (json['category'] ?? 'Rau củ').toString(),
      thumbnailUrl: json['thumbnail_url']?.toString(),
      spoilageSigns: rawSpoilageSigns.map((e) => e.toString()).toList(),
      overnightOutPolicy: (json['overnight_out_policy'] ?? 'check_storage')
          .toString(),
      methods: rawMethods
          .map((e) => PreservationMethod.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DetectedFoodItem {
  String detectedName;
  FoodGuide? matchedGuide;
  bool selectedForPantry;
  DateTime? packageExpiry;

  DetectedFoodItem({
    required this.detectedName,
    this.matchedGuide,
    this.selectedForPantry = true,
    this.packageExpiry,
  });
}
