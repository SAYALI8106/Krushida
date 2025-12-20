// lib/src/features/farmer_profile/data/crop_repository.dart

import 'crop_item.dart';

/// Abstraction for where crop master data comes from
/// (mock list, Firestore, REST API, etc.)
abstract class CropRepository {
  /// languageCode = 'mr' | 'en' (later you can add more)
  Future<List<CropItem>> fetchCrops({String languageCode = 'mr'});
}
