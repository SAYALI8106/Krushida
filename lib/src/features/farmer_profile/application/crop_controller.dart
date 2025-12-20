// lib/src/features/farmer_profile/application/crop_controller.dart

import 'package:flutter/foundation.dart';

import '../data/crop_item.dart';
import '../data/crop_repository.dart';

class CropController extends ChangeNotifier {
  final CropRepository _repository;

  CropController({required CropRepository cropRepository})
    : _repository = cropRepository;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  List<CropItem> _availableCrops = [];
  List<CropItem> get availableCrops => _availableCrops;

  /// Selected crop labels (Marathi strings) – this is what you save in Firestore.
  final List<String> _selectedCrops = [];
  List<String> get selectedCrops => List.unmodifiable(_selectedCrops);

  // ---------------- LOAD FROM REPO ----------------

  Future<void> loadCrops({String languageCode = 'mr'}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _availableCrops = await _repository.fetchCrops(
        languageCode: languageCode,
      );
    } catch (_) {
      _error = 'पीक यादी लोड करता आली नाही. कृपया पुन्हा प्रयत्न करा.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ---------------- SELECTION ----------------

  void toggleCrop(String label) {
    if (_selectedCrops.contains(label)) {
      _selectedCrops.remove(label);
    } else {
      _selectedCrops.add(label);
    }
    notifyListeners();
  }

  /// For "इतर पीक जोडा…" dialog.
  void addCustomCrop(String label) {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return;
    if (!_selectedCrops.contains(trimmed)) {
      _selectedCrops.add(trimmed);
      notifyListeners();
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
