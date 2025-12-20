// lib/src/features/farmer_profile/data/mock_crop_repository.dart

import 'dart:async';

import 'crop_item.dart';
import 'crop_repository.dart';

/// TEMPORARY in-memory list.
/// Good for UI development & when Firestore list is not ready.
class MockCropRepository implements CropRepository {
  @override
  Future<List<CropItem>> fetchCrops({String languageCode = 'mr'}) async {
    await Future.delayed(const Duration(milliseconds: 120));

    return const [
      CropItem(code: 'soybean', label: 'सोयाबीन'),
      CropItem(code: 'cotton', label: 'कापूस'),
      CropItem(code: 'chickpea', label: 'हरभरा'),
      CropItem(code: 'wheat', label: 'गहू'),
      CropItem(code: 'maize', label: 'मका'),
      CropItem(code: 'sugarcane', label: 'ऊस'),
    ];
  }
}
