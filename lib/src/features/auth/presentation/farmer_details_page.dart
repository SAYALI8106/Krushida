// lib/src/features/auth/presentation/farmer_details_page.dart
// Farmer Registration Screen for Krushida AgriTech
// Material 3 | Marathi-first | Firestore-ready (uses mandi as location unit)

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:krushida/src/features/home/presentation/home_page.dart';

import 'package:krushida/src/features/farmer_profile/application/crop_controller.dart';
import 'package:krushida/src/features/farmer_profile/data/crop_item.dart';
import 'package:krushida/src/features/farmer_profile/data/crop_repository.dart';

import 'package:krushida/src/features/farmer_profile/data/firestore_crop_repository.dart';
import 'package:krushida/src/features/location/data/firestore_location_repository.dart';

/// ============================================================================
/// DATA MODELS
/// ============================================================================

class FarmerProfile {
  String? uid;
  String name;
  String phone;
  String? email;
  String language; // 'mr', 'en'
  LocationData location;
  List<String> crops; // crop codes or labels
  String farmSize; // '<1', '1-3', '3-5', '5+'
  String irrigation; // 'rainfed', 'borewell', 'canal', 'drip'
  String farmingType; // 'organic', 'chemical', 'mixed'
  bool profileCompleted;
  DateTime createdAt;
  DateTime updatedAt;

  FarmerProfile({
    this.uid,
    required this.name,
    required this.phone,
    this.email,
    this.language = 'mr',
    required this.location,
    required this.crops,
    required this.farmSize,
    required this.irrigation,
    required this.farmingType,
    this.profileCompleted = true,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'name': name,
      'phone': phone,
      'email': email,
      'language': language,
      'location': location.toMap(),
      'crops': crops,
      'farmSize': farmSize,
      'irrigation': irrigation,
      'farmingType': farmingType,
      'profileCompleted': profileCompleted,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

class LocationData {
  String stateCode;
  String districtCode;
  String talukaCode;
  String mandiCode;
  String stateName;
  String districtName;
  String talukaName;
  String mandiName;

  LocationData({
    required this.stateCode,
    required this.districtCode,
    required this.talukaCode,
    required this.mandiCode,
    required this.stateName,
    required this.districtName,
    required this.talukaName,
    required this.mandiName,
  });

  Map<String, dynamic> toMap() {
    return {
      'stateCode': stateCode,
      'districtCode': districtCode,
      'talukaCode': talukaCode,
      'mandiCode': mandiCode,
      'stateName': stateName,
      'districtName': districtName,
      'talukaName': talukaName,
      'mandiName': mandiName,
    };
  }
}

/// ============================================================================
/// CONSTANTS – palette + code values
/// ============================================================================

const Color kPrimaryGreen = Color(0xFF2E7D32);
const Color kSecondaryGreen = Color(0xFF66BB6A);
const Color kAccentYellow = Color(0xFFFBC02D);

const Map<String, String> kFarmingTypes = {
  'organic': 'सेंद्रिय',
  'chemical': 'रासायनिक',
  'mixed': 'मिश्र',
};

const Map<String, String> kFarmSizes = {
  '<1': '< 1 एकर',
  '1-3': '1–3 एकर',
  '3-5': '3–5 एकर',
  '5+': '5+ एकर',
};

const Map<String, String> kIrrigationTypes = {
  'rainfed': 'पावसावर अवलंबून',
  'borewell': 'बोअरवेल',
  'canal': 'कालवा',
  'drip': 'ठिबक',
};

/// ============================================================================
/// SCREEN WIDGET
/// ============================================================================

class FarmerDetailsPage extends StatefulWidget {
  final String phoneNumber;

  // allow injection for easier testing
  final LocationRepository locationRepository;
  final CropRepository cropRepository;

  FarmerDetailsPage({
    Key? key,
    required this.phoneNumber,
    LocationRepository? locationRepository,
    CropRepository? cropRepository,
  }) : locationRepository = locationRepository ?? FirestoreLocationRepository(),
       cropRepository = cropRepository ?? FirestoreCropRepository(),
       super(key: key);

  @override
  State<FarmerDetailsPage> createState() => _FarmerDetailsScreenState();
}

class _FarmerDetailsScreenState extends State<FarmerDetailsPage>
    with SingleTickerProviderStateMixin {
  // Controllers
  final TextEditingController _nameController = TextEditingController();

  // Steps
  int _currentStep = 0;

  // Location data (dynamic maps from Firestore)
  List<Map<String, dynamic>> _states = [];
  List<Map<String, dynamic>> _districts = [];
  List<Map<String, dynamic>> _talukas = [];
  List<Map<String, dynamic>> _mandis = [];

  String? _selectedStateCode;
  String? _selectedDistrictCode;
  String? _selectedTalukaCode;
  String? _selectedMandiCode;

  // dropdown encoded value (either "MANDI::<code>" or "UP::<code>::<upName>")
  String? _selectedMandiDropdownValue;

  // if user picked an up-bajar, store its name here (Marathi preferred)
  String? _selectedMandiSub;

  // display name (Marathi) for chosen selections
  String? _selectedStateName;
  String? _selectedDistrictName;
  String? _selectedTalukaName;
  String? _selectedMandiName;

  // raw mandi doc (so we can read upbajarSamitis, mainCrops, mandiAddress, etc.)
  Map<String, dynamic>? _selectedMandiRaw;

  // Language
  String _selectedLanguage = 'mr';

  // Crops
  List<CropItem> _allCrops = [];
  final List<String> _selectedCropLabels = [];

  // Farming attributes
  String? _selectedFarmingType;
  String? _selectedFarmSize;
  String? _selectedIrrigation;

  // Errors
  final Map<String, String> _errors = {};

  // Animation
  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;

  // Saving flag
  bool _isSaving = false;

  // Loading flags for dropdowns
  bool _loadingStates = false;
  bool _loadingDistricts = false;
  bool _loadingTalukas = false;
  bool _loadingMandis = false;
  bool _loadingCrops = false;

  // Simple in-memory cache to avoid repeated reads during same session
  final Map<String, List<Map<String, dynamic>>> _cache = {};

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );

    _animationController.forward();

    // ✅ WAIT FOR AUTH TO BE READY
    FirebaseAuth.instance.authStateChanges().first.then((user) {
      if (user == null) {
        debugPrint('❌ Auth not ready yet');
        return;
      }

      debugPrint('✅ Auth ready: ${user.uid}');
      _loadInitialData(); // ✅ SAFE NOW
    });
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _loadingStates = true;
      _loadingCrops = true;
    });

    try {
      final statesFuture = widget.locationRepository.fetchStates();
      // fetchCrops may accept languageCode optionally — repository implementations handle it
      final cropsFuture = widget.cropRepository.fetchCrops();

      final results = await Future.wait([statesFuture, cropsFuture]);
      final states = results[0] as List<Map<String, dynamic>>;
      final crops = results[1] as List<CropItem>;

      debugPrint('✅ _loadInitialData: states.length=${states.length}');
      if (states.isNotEmpty) debugPrint('  first state: ${states.first}');

      debugPrint('✅ _loadInitialData: crops.length=${crops.length}');
      if (crops.isNotEmpty) debugPrint('  first crop: ${crops.first.label}');

      if (!mounted) return;
      setState(() {
        _states = states;
        _allCrops = crops;
      });
    } catch (e, st) {
      debugPrint('❌ _loadInitialData ERROR: $e\n$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'स्थान किंवा पीक डेटा आणताना त्रुटी आली: ${e.toString()}',
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _loadingStates = false;
        _loadingCrops = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  /// ========================================================================
  /// VALIDATION
  /// ========================================================================

  bool _validateStep(int step) {
    _errors.clear();

    if (step == 0) {
      if (_nameController.text.trim().isEmpty) {
        _errors['name'] = 'कृपया नाव प्रविष्ट करा';
      }
      if (_selectedStateCode == null) {
        _errors['state'] = 'कृपया राज्य निवडा';
      }
      if (_selectedDistrictCode == null) {
        _errors['district'] = 'कृपया जिल्हा निवडा';
      }
      if (_selectedTalukaCode == null) {
        _errors['taluka'] = 'कृपया तालुका निवडा';
      }
      if (_selectedMandiCode == null) {
        _errors['mandi'] = 'कृपया जवळची बाजार समिती/मंडी निवडा';
      }
    } else {
      if (_selectedCropLabels.isEmpty) {
        _errors['crops'] = 'किमान एक पीक निवडणे आवश्यक आहे';
      }
      if (_selectedFarmingType == null) {
        _errors['farmingType'] = 'शेती प्रकार निवडा';
      }
      if (_selectedFarmSize == null) {
        _errors['farmSize'] = 'शेत आकार निवडा';
      }
      if (_selectedIrrigation == null) {
        _errors['irrigation'] = 'सिंचन प्रकार निवडा';
      }
    }

    setState(() {});
    return _errors.isEmpty;
  }

  /// ========================================================================
  /// STEP NAVIGATION + SUBMIT
  /// ========================================================================

  void _goToNextStep() {
    if (_validateStep(_currentStep)) {
      setState(() => _currentStep = 1);
      _animationController
        ..reset()
        ..forward();
    }
  }

  void _goToPreviousStep() {
    setState(() => _currentStep = 0);
    _animationController
      ..reset()
      ..forward();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_validateStep(_currentStep)) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('User not authenticated')));
      return;
    }

    final uid = user.uid;
    final phone = user.phoneNumber ?? widget.phoneNumber;
    final now = DateTime.now();

    final profile = FarmerProfile(
      uid: uid, // ✅ STORE UID
      name: _nameController.text.trim(),
      phone: phone,
      language: _selectedLanguage,
      location: LocationData(
        stateCode: _selectedStateCode!,
        districtCode: _selectedDistrictCode!,
        talukaCode: _selectedTalukaCode!,
        mandiCode: _selectedMandiCode!,
        stateName: _selectedStateName ?? '',
        districtName: _selectedDistrictName ?? '',
        talukaName: _selectedTalukaName ?? '',
        mandiName: _selectedMandiName ?? '',
      ),
      crops: List<String>.from(_selectedCropLabels),
      farmSize: _selectedFarmSize!,
      irrigation: _selectedIrrigation!,
      farmingType: _selectedFarmingType!,
      createdAt: now,
      updatedAt: now,
    );

    setState(() => _isSaving = true);

    try {
      await FirebaseFirestore.instance
          .collection('farmers')
          .doc(uid) // ✅ UID AS DOCUMENT ID
          .set(profile.toFirestore(), SetOptions(merge: true));

      if (!mounted) return;

      setState(() => _isSaving = false);
      _showSuccessDialog();
    } catch (e, st) {
      debugPrint('❌ Firestore save error: $e');
      debugPrint('$st');

      if (!mounted) return;

      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'माहिती जतन करताना त्रुटी आली. कृपया पुन्हा प्रयत्न करा.',
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              '🎉 स्वागत आहे!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            content: const Text(
              'तुमची माहिती यशस्वीरीत्या जतन झाली. कृषिदा मध्ये आपले स्वागत! 🌱',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.4),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              ElevatedButton(
                onPressed: () {
                  // 1️⃣ Close dialog
                  Navigator.of(context).pop();

                  // 2️⃣ Navigate to HomePage and clear back stack
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const HomePage()),
                    (route) => false,
                  );
                },

                style: ElevatedButton.styleFrom(
                  backgroundColor: kAccentYellow,
                  foregroundColor: Colors.black87,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 10,
                  ),
                ),
                child: const Text(
                  'सुरू करा',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
    );
  }

  /// ========================================================================
  /// HELPERS: load sub-lists
  /// ========================================================================

  Future<void> _onStateSelected(Map<String, dynamic>? state) async {
    if (state == null || state.isEmpty) return;
    final stateCode = state['code']?.toString() ?? '';
    final stateNameMr =
        (state['nameMr'] ?? state['nameEn'] ?? stateCode).toString();

    setState(() {
      _selectedStateCode = stateCode;
      _selectedStateName = stateNameMr;
      _selectedDistrictCode = null;
      _selectedDistrictName = null;
      _selectedTalukaCode = null;
      _selectedTalukaName = null;
      _selectedMandiCode = null;
      _selectedMandiName = null;
      _selectedMandiSub = null;
      _selectedMandiDropdownValue = null;
      _selectedMandiRaw = null;
      _districts = [];
      _talukas = [];
      _mandis = [];
      _loadingDistricts = true;
      _errors.remove('state');
    });

    final cacheKey = 'districts_$stateCode';
    try {
      List<Map<String, dynamic>> districts;
      if (_cache.containsKey(cacheKey)) {
        districts = _cache[cacheKey]!;
      } else {
        districts = await widget.locationRepository.fetchDistricts(stateCode);
        _cache[cacheKey] = districts;
      }
      if (!mounted) return;
      setState(() {
        _districts = districts;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('जिल्हा डेटा आणण्यात अडचण')));
    } finally {
      if (!mounted) return;
      setState(() => _loadingDistricts = false);
    }
  }

  Future<void> _onDistrictSelected(Map<String, dynamic>? district) async {
    if (district == null || district.isEmpty) return;
    final districtCode = district['code']?.toString() ?? '';
    final districtNameMr =
        (district['nameMr'] ?? district['nameEn'] ?? districtCode).toString();

    setState(() {
      _selectedDistrictCode = districtCode;
      _selectedDistrictName = districtNameMr;
      _selectedTalukaCode = null;
      _selectedTalukaName = null;
      _selectedMandiCode = null;
      _selectedMandiName = null;
      _selectedMandiSub = null;
      _selectedMandiDropdownValue = null;
      _selectedMandiRaw = null;
      _talukas = [];
      _mandis = [];
      _loadingTalukas = true;
      _errors.remove('district');
    });

    final cacheKey = 'talukas_${_selectedStateCode}_$districtCode';
    try {
      List<Map<String, dynamic>> talukas;
      if (_cache.containsKey(cacheKey)) {
        talukas = _cache[cacheKey]!;
      } else {
        talukas = await widget.locationRepository.fetchTalukas(
          _selectedStateCode!,
          districtCode,
        );
        _cache[cacheKey] = talukas;
      }
      if (!mounted) return;
      setState(() {
        _talukas = talukas;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('तालुका डेटा आणण्यात अडचण')));
    } finally {
      if (!mounted) return;
      setState(() => _loadingTalukas = false);
    }
  }

  Future<void> _onTalukaSelected(Map<String, dynamic>? taluka) async {
    if (taluka == null || taluka.isEmpty) return;
    final talukaCode = taluka['code']?.toString() ?? '';
    final talukaNameMr =
        (taluka['nameMr'] ?? taluka['nameEn'] ?? talukaCode).toString();

    setState(() {
      _selectedTalukaCode = talukaCode;
      _selectedTalukaName = talukaNameMr;
      _selectedMandiCode = null;
      _selectedMandiName = null;
      _selectedMandiSub = null;
      _selectedMandiDropdownValue = null;
      _selectedMandiRaw = null;
      _mandis = [];
      _loadingMandis = true;
      _errors.remove('taluka');
    });

    final cacheKey = 'mandis_$talukaCode';
    try {
      List<Map<String, dynamic>> mandis;
      if (_cache.containsKey(cacheKey)) {
        mandis = _cache[cacheKey]!;
      } else {
        mandis = await widget.locationRepository.fetchMandis(talukaCode);
        _cache[cacheKey] = mandis;
      }
      if (!mounted) return;
      setState(() {
        _mandis = mandis;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('बाजार/मंडी डेटा आणण्यात अडचण')),
      );
    } finally {
      if (!mounted) return;
      setState(() => _loadingMandis = false);
    }
  }

  /// ========================================================================
  /// BUILD
  /// ========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4FAF4),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildProgressBar(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child:
                            _currentStep == 0
                                ? _buildStepOne()
                                : _buildStepTwo(),
                      ),
                    ),
                  );
                },
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  /// HEADER + PROGRESS
  Widget _buildHeader() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [kPrimaryGreen, kSecondaryGreen],
        ),
        boxShadow: [
          BoxShadow(
            color: kPrimaryGreen.withOpacity(0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/branding/krushida_icon.png',
                width: 39,
                height: 39,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 8),
              const Text(
                'कृषिदा',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),

          const SizedBox(height: 4),
          Text(
            'आपल्या शेतीचा विश्वासू डिजिटल साथीदार',
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'मोबाईल: +91 ${widget.phoneNumber}',
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (_currentStep + 1) / 2,
                backgroundColor: Colors.grey[300],
                minHeight: 7,
                valueColor: const AlwaysStoppedAnimation<Color>(kPrimaryGreen),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${_currentStep + 1} / 2',
            style: const TextStyle(
              color: kPrimaryGreen,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  /// STEP 1 – BASIC + LOCATION
  Widget _buildStepOne() {
    return Column(
      children: [
        _buildSection(
          icon: Icons.person,
          iconColor: kPrimaryGreen,
          title: 'मूलभूत माहिती',
          children: [
            _buildTextField(
              controller: _nameController,
              label: 'शेतकरी संपूर्ण नाव *',
              hint: 'उदा. विराज पाटील',
              errorKey: 'name',
            ),
            const SizedBox(height: 16),
            _buildLanguageSelector(),
          ],
        ),
        const SizedBox(height: 20),
        _buildSection(
          icon: Icons.location_on,
          iconColor: kAccentYellow,
          title: 'स्थान माहिती',
          children: [
            // STATE dropdown (code-based value)
            _buildLabel('राज्य *'),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color:
                    !_loadingStates && _states.isNotEmpty
                        ? Colors.white
                        : Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      _errors['state'] != null
                          ? Colors.red[400]!
                          : Colors.grey[300]!,
                  width: 1.5,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedStateCode,
                  isExpanded: true,
                  hint: Text(
                    'राज्य निवडा',
                    style: TextStyle(color: Colors.grey[400], fontSize: 14),
                  ),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  style: const TextStyle(fontSize: 15, color: Colors.black87),
                  items:
                      _states.map((m) {
                        final code = (m['code'] ?? '').toString();
                        final label =
                            (m['nameMr'] ?? m['nameEn'] ?? code).toString();
                        return DropdownMenuItem<String>(
                          value: code,
                          child: Text(label),
                        );
                      }).toList(),
                  onChanged:
                      !_loadingStates && _states.isNotEmpty
                          ? (code) async {
                            if (code == null) return;
                            final selected = _states.firstWhere(
                              (m) => (m['code'] ?? '').toString() == code,
                              orElse: () => <String, dynamic>{},
                            );
                            if (selected.isEmpty) return;
                            await _onStateSelected(selected);
                          }
                          : null,
                ),
              ),
            ),
            if (_errors['state'] != null) ...[
              const SizedBox(height: 4),
              _buildErrorText(_errors['state']!),
            ],
            const SizedBox(height: 14),

            // DISTRICT dropdown
            _buildLabel('जिल्हा *'),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color:
                    !_loadingDistricts && _districts.isNotEmpty
                        ? Colors.white
                        : Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      _errors['district'] != null
                          ? Colors.red[400]!
                          : Colors.grey[300]!,
                  width: 1.5,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedDistrictCode,
                  isExpanded: true,
                  hint: Text(
                    'जिल्हा निवडा',
                    style: TextStyle(color: Colors.grey[400], fontSize: 14),
                  ),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  style: const TextStyle(fontSize: 15, color: Colors.black87),
                  items:
                      _districts.map((m) {
                        final code = (m['code'] ?? '').toString();
                        final label =
                            (m['nameMr'] ?? m['nameEn'] ?? code).toString();
                        return DropdownMenuItem<String>(
                          value: code,
                          child: Text(label),
                        );
                      }).toList(),
                  onChanged:
                      !_loadingDistricts && _districts.isNotEmpty
                          ? (code) async {
                            if (code == null) return;
                            final selected = _districts.firstWhere(
                              (m) => (m['code'] ?? '').toString() == code,
                              orElse: () => <String, dynamic>{},
                            );
                            if (selected.isEmpty) return;
                            await _onDistrictSelected(selected);
                          }
                          : null,
                ),
              ),
            ),
            if (_errors['district'] != null) ...[
              const SizedBox(height: 4),
              _buildErrorText(_errors['district']!),
            ],
            const SizedBox(height: 14),

            // TALUKA dropdown
            _buildLabel('तालुका *'),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color:
                    !_loadingTalukas && _talukas.isNotEmpty
                        ? Colors.white
                        : Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      _errors['taluka'] != null
                          ? Colors.red[400]!
                          : Colors.grey[300]!,
                  width: 1.5,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedTalukaCode,
                  isExpanded: true,
                  hint: Text(
                    'तालुका निवडा',
                    style: TextStyle(color: Colors.grey[400], fontSize: 14),
                  ),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  style: const TextStyle(fontSize: 15, color: Colors.black87),
                  items:
                      _talukas.map((m) {
                        final code = (m['code'] ?? '').toString();
                        final label =
                            (m['nameMr'] ?? m['nameEn'] ?? code).toString();
                        return DropdownMenuItem<String>(
                          value: code,
                          child: Text(label),
                        );
                      }).toList(),
                  onChanged:
                      !_loadingTalukas && _talukas.isNotEmpty
                          ? (code) async {
                            if (code == null) return;
                            final selected = _talukas.firstWhere(
                              (m) => (m['code'] ?? '').toString() == code,
                              orElse: () => <String, dynamic>{},
                            );
                            if (selected.isEmpty) return;
                            await _onTalukaSelected(selected);
                          }
                          : null,
                ),
              ),
            ),
            if (_errors['taluka'] != null) ...[
              const SizedBox(height: 4),
              _buildErrorText(_errors['taluka']!),
            ],
            const SizedBox(height: 14),

            // MANDI dropdown (now includes main mandi + upbajar samitis)
            _buildLabel('जवळची बाजार समिती / मंडी *'),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color:
                    !_loadingMandis && _mandis.isNotEmpty
                        ? Colors.white
                        : Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      _errors['mandi'] != null
                          ? Colors.red[400]!
                          : Colors.grey[300]!,
                  width: 1.5,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedMandiDropdownValue,
                  isExpanded: true,
                  hint: Text(
                    'बाजार/मंडी निवडा',
                    style: TextStyle(color: Colors.grey[400], fontSize: 14),
                  ),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  style: const TextStyle(fontSize: 15, color: Colors.black87),
                  items: _buildMandiDropdownItems(),
                  onChanged:
                      !_loadingMandis && _mandis.isNotEmpty
                          ? (rawValue) {
                            if (rawValue == null) return;
                            _handleMandiDropdownSelection(rawValue);
                          }
                          : null,
                ),
              ),
            ),
            if (_errors['mandi'] != null) ...[
              const SizedBox(height: 4),
              _buildErrorText(_errors['mandi']!),
            ],

            // --------------- MANDI DETAILS PANEL (main name + up-bajar chips) ---------------
            if (_selectedMandiRaw != null) ...[
              const SizedBox(height: 12),
              _buildSection(
                icon: Icons.storefront,
                iconColor: kAccentYellow,
                title: 'बाजार माहिती',
                children: [
                  // Main mandi name
                  Builder(
                    builder: (ctx) {
                      final raw = _selectedMandiRaw!;
                      final mainEn =
                          (raw['mandiNameEn'] ??
                                  raw['nameEn'] ??
                                  raw['address'] ??
                                  '')
                              .toString()
                              .trim();
                      final mainMr =
                          (raw['mandiNameMr'] ?? raw['nameMr'] ?? mainEn)
                              .toString()
                              .trim();
                      final mainDisplay =
                          _selectedLanguage == 'mr' ? mainMr : mainEn;
                      if (mainDisplay.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 6),
                          const Text(
                            'मुख्य बाजार समिती',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            mainDisplay,
                            style: const TextStyle(fontSize: 14),
                          ),
                          const SizedBox(height: 8),
                        ],
                      );
                    },
                  ),

                  // upbajarSamitis (sub-markets) — normalized as List<String> in repository
                  Builder(
                    builder: (ctx) {
                      final raw = _selectedMandiRaw!;
                      final dynamic upRaw =
                          raw['upbajarSamitis'] ??
                          raw['upbajarSamitisArray'] ??
                          raw['upBajarSamitis'] ??
                          raw['upBajar'];
                      final List<String> parts = <String>[];

                      if (upRaw == null) {
                        // nothing
                      } else if (upRaw is List) {
                        for (final e in upRaw) {
                          final s = e?.toString() ?? '';
                          if (s.trim().isNotEmpty) parts.add(s.trim());
                        }
                      } else if (upRaw is String) {
                        parts.addAll(
                          upRaw
                              .split(RegExp(r'[,\t\n;]+'))
                              .map((s) => s.trim())
                              .where((s) => s.isNotEmpty),
                        );
                      }

                      if (parts.isEmpty) return const SizedBox.shrink();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 6),
                          const Text(
                            'उप-बाजार समित्या',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children:
                                parts.map((p) {
                                  final isSelectedSub =
                                      _selectedMandiSub != null &&
                                      _selectedMandiSub == p;
                                  return InputChip(
                                    label: Text(
                                      p,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    selected: isSelectedSub,
                                    onSelected: (_) {
                                      // also set the dropdown encoded value so the UI looks selected consistently
                                      final mandiCode =
                                          (_selectedMandiRaw?['mandiCode'] ??
                                                  _selectedMandiRaw?['code'] ??
                                                  '')
                                              .toString();
                                      final encoded = 'UP::$mandiCode::$p';
                                      _handleMandiDropdownSelection(encoded);
                                    },
                                  );
                                }).toList(),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ],
            // -------------------------------------------------------------------------------
          ],
        ),
      ],
    );
  }

  /// Build mandi dropdown items combining main mandi and its up-bajar entries.
  List<DropdownMenuItem<String>> _buildMandiDropdownItems() {
    final items = <DropdownMenuItem<String>>[];

    for (final mandi in _mandis) {
      final mandiCode = (mandi['code'] ?? '').toString();
      final mainLabel =
          (mandi['nameMr'] ?? mandi['nameEn'] ?? mandiCode).toString();

      // main mandi item — encoded as MANDI::<code>
      items.add(
        DropdownMenuItem<String>(
          value: 'MANDI::$mandiCode',
          child: Text(mainLabel),
        ),
      );

      // up-bajar items (if any) — encoded as UP::<mandiCode>::<upName>
      final dynamic upRaw =
          mandi['upbajarSamitis'] ??
          mandi['upbajarSamitisArray'] ??
          mandi['upBajarSamitis'];
      List<String> upList = [];
      if (upRaw is List) {
        upList =
            upRaw
                .map((e) => e?.toString() ?? '')
                .where((s) => s.trim().isNotEmpty)
                .map((s) => s.trim())
                .toList();
      } else if (upRaw is String) {
        upList =
            upRaw
                .split(RegExp(r'[,\t\n;]+'))
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();
      }

      for (final up in upList) {
        // display the up name (no prefix) so user sees sub-market name directly
        items.add(
          DropdownMenuItem<String>(
            value: 'UP::$mandiCode::$up',
            child: Padding(
              padding: const EdgeInsets.only(left: 10.0),
              child: Text(up),
            ),
          ),
        );
      }
    }

    return items;
  }

  /// Handles selection values from mandi dropdown.
  /// Accepts encoded values:
  /// - "MANDI::<mandiCode>"  -> select main mandi
  /// - "UP::<mandiCode>::<upName>" -> select up-bajar samiti under mandi
  void _handleMandiDropdownSelection(String encodedValue) {
    try {
      if (encodedValue.startsWith('MANDI::')) {
        final mandiCode = encodedValue.split('::').elementAt(1);
        final selected = _mandis.firstWhere(
          (m) => (m['code'] ?? '').toString() == mandiCode,
          orElse: () => <String, dynamic>{},
        );
        if (selected.isEmpty) return;
        setState(() {
          _selectedMandiDropdownValue = encodedValue;
          _selectedMandiCode = mandiCode;
          _selectedMandiSub = null;
          _selectedMandiName =
              (selected['nameMr'] ?? selected['nameEn'] ?? mandiCode)
                  .toString();
          _selectedMandiRaw =
              selected['raw'] is Map<String, dynamic>
                  ? Map<String, dynamic>.from(selected['raw'] as Map)
                  : <String, dynamic>{};
          _errors.remove('mandi');
        });
      } else if (encodedValue.startsWith('UP::')) {
        // format: UP::<mandiCode>::<upName (may contain :: in name? unlikely) >
        final parts = encodedValue.split('::');
        if (parts.length < 3) return;
        final mandiCode = parts[1];
        // join rest as up name (in case up name contained '::')
        final upName = parts.sublist(2).join('::');
        final selected = _mandis.firstWhere(
          (m) => (m['code'] ?? '').toString() == mandiCode,
          orElse: () => <String, dynamic>{},
        );
        if (selected.isEmpty) return;
        setState(() {
          _selectedMandiDropdownValue = encodedValue;
          _selectedMandiCode = mandiCode; // main mandi code kept
          _selectedMandiSub = upName;
          _selectedMandiName = upName; // display/save the upbajar name
          _selectedMandiRaw =
              selected['raw'] is Map<String, dynamic>
                  ? Map<String, dynamic>.from(selected['raw'] as Map)
                  : <String, dynamic>{};
          _errors.remove('mandi');
        });
      }
    } catch (e, st) {
      debugPrint('⚠️ _handleMandiDropdownSelection error: $e\n$st');
    }
  }

  /// STEP 2 – CROPS + FARM DETAILS
  Widget _buildStepTwo() {
    return Column(
      children: [
        _buildSection(
          icon: Icons.agriculture,
          iconColor: kPrimaryGreen,
          title: 'पीक माहिती',
          children: [
            _buildLabel('मुख्य पिके *'),
            const SizedBox(height: 10),
            _buildCropSelector(),
            if (_errors['crops'] != null) ...[
              const SizedBox(height: 6),
              _buildErrorText(_errors['crops']!),
            ],
            const SizedBox(height: 18),
            _buildLabel('शेती प्रकार *'),
            const SizedBox(height: 8),
            _buildChipGroup(
              options: kFarmingTypes,
              selectedCode: _selectedFarmingType,
              errorKey: 'farmingType',
              onSelected: (code) {
                setState(() {
                  _selectedFarmingType = code;
                  _errors.remove('farmingType');
                });
              },
            ),
            if (_errors['farmingType'] != null) ...[
              const SizedBox(height: 6),
              _buildErrorText(_errors['farmingType']!),
            ],
            const SizedBox(height: 18),
            _buildLabel('शेत आकार *'),
            const SizedBox(height: 8),
            _buildChipGroup(
              options: kFarmSizes,
              selectedCode: _selectedFarmSize,
              errorKey: 'farmSize',
              columns: 2,
              onSelected: (code) {
                setState(() {
                  _selectedFarmSize = code;
                  _errors.remove('farmSize');
                });
              },
            ),
            if (_errors['farmSize'] != null) ...[
              const SizedBox(height: 6),
              _buildErrorText(_errors['farmSize']!),
            ],
          ],
        ),
        const SizedBox(height: 20),
        _buildSection(
          icon: Icons.water_drop,
          iconColor: Colors.blue,
          title: 'सिंचन माहिती',
          children: [
            _buildLabel('सिंचन प्रकार *'),
            const SizedBox(height: 8),
            _buildChipGroup(
              options: kIrrigationTypes,
              selectedCode: _selectedIrrigation,
              errorKey: 'irrigation',
              columns: 2,
              onSelected: (code) {
                setState(() {
                  _selectedIrrigation = code;
                  _errors.remove('irrigation');
                });
              },
            ),
            if (_errors['irrigation'] != null) ...[
              const SizedBox(height: 6),
              _buildErrorText(_errors['irrigation']!),
            ],
          ],
        ),
      ],
    );
  }

  /// REUSABLE WIDGETS (unchanged styling)
  Widget _buildSection({
    required IconData icon,
    required Color iconColor,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green[100]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildLabel(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: Colors.black87,
    ),
  );
  Widget _buildErrorText(String text) =>
      Text(text, style: const TextStyle(fontSize: 12, color: Colors.red));

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required String errorKey,
  }) {
    final error = _errors[errorKey];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(label),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          style: const TextStyle(fontSize: 16),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey[400]),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: error != null ? Colors.red[400]! : Colors.grey[300]!,
                width: 1.5,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: error != null ? Colors.red[400]! : Colors.grey[300]!,
                width: 1.5,
              ),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
              borderSide: BorderSide(color: kPrimaryGreen, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
          ),
          onChanged: (_) {
            if (_errors.containsKey(errorKey))
              setState(() => _errors.remove(errorKey));
          },
        ),
        if (error != null) ...[
          const SizedBox(height: 4),
          _buildErrorText(error),
        ],
      ],
    );
  }

  Widget _buildLanguageSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel('भाषा निवड'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _buildLanguageButton('🇮🇳 मराठी', 'mr')),
            const SizedBox(width: 8),
            Expanded(child: _buildLanguageButton('🌍 English', 'en')),
          ],
        ),
      ],
    );
  }

  Widget _buildLanguageButton(String text, String code) {
    final isSelected = _selectedLanguage == code;
    return Material(
      color: isSelected ? kPrimaryGreen : Colors.grey[100],
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => setState(() => _selectedLanguage = code),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          child: Text(
            text,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.black87,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCropSelector() {
    return Consumer<CropController>(
      builder: (context, cropController, _) {
        // If CropController is present and populated, prefer it; otherwise use local _allCrops
        final available =
            cropController.availableCrops.isNotEmpty
                ? cropController.availableCrops
                : _allCrops;
        final loadingFromController =
            cropController.isLoading && available.isEmpty;

        if (loadingFromController) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }

        final chips = <Widget>[];

        for (final CropItem crop in available) {
          final isSelected = _selectedCropLabels.contains(crop.label);

          chips.add(
            Material(
              color: isSelected ? kPrimaryGreen : Colors.grey[100],
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  setState(() => _errors.remove('crops'));
                  setState(() {
                    if (isSelected) {
                      _selectedCropLabels.remove(crop.label);
                    } else {
                      _selectedCropLabels.add(crop.label);
                    }
                  });
                  // sync with controller if present
                  if (cropController.availableCrops.isNotEmpty) {
                    cropController.toggleCrop(crop.label);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Text(
                    crop.label,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        // "इतर" chip - add custom crop
        chips.add(
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () async {
                final custom = await _showAddCropDialog(context);
                if (custom != null && custom.trim().isNotEmpty) {
                  setState(() => _errors.remove('crops'));
                  // add to local list and select
                  setState(() {
                    _allCrops.insert(
                      0,
                      CropItem(
                        code: custom.toLowerCase().replaceAll(' ', '_'),
                        label: custom,
                      ),
                    );
                    _selectedCropLabels.add(custom);
                  });
                  // notify controller if exists
                  final cropController = Provider.of<CropController>(
                    context,
                    listen: false,
                  );
                  if (cropController.availableCrops.isNotEmpty) {
                    cropController.addCustomCrop(custom);
                  }
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, size: 18, color: kPrimaryGreen),
                    SizedBox(width: 6),
                    Text(
                      'इतर पीक जोडा…',
                      style: TextStyle(
                        color: kPrimaryGreen,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        return Wrap(spacing: 8, runSpacing: 8, children: chips);
      },
    );
  }

  Future<String?> _showAddCropDialog(BuildContext context) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('इतर पीक जोडा'),
            content: TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'पिकाचे नाव (मराठीत)',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('रद्द करा'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
                child: const Text('जोडा'),
              ),
            ],
          ),
    );
  }

  Widget _buildChipGroup({
    required Map<String, String> options,
    required String? selectedCode,
    required String errorKey,
    required ValueChanged<String> onSelected,
    int columns = 3,
  }) {
    final entries = options.entries.toList();
    final error = _errors[errorKey];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: entries.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 2.5,
          ),
          itemBuilder: (context, index) {
            final entry = entries[index];
            final isSelected = selectedCode == entry.key;
            return Material(
              color: isSelected ? kPrimaryGreen : Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => onSelected(entry.key),
                borderRadius: BorderRadius.circular(12),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      entry.value,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        if (error != null) ...[
          const SizedBox(height: 4),
          _buildErrorText(error),
        ],
      ],
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          if (_currentStep == 1)
            TextButton(
              onPressed: _isSaving ? null : _goToPreviousStep,
              child: const Text(
                'मागे',
                style: TextStyle(
                  color: kPrimaryGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            const SizedBox(width: 8),
          const Spacer(),
          Expanded(
            child: SizedBox(
              height: 46,
              child: ElevatedButton(
                onPressed:
                    _isSaving
                        ? null
                        : (_currentStep == 0 ? _goToNextStep : _submit),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimaryGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 10,
                  ),
                ),
                child:
                    _isSaving
                        ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                        : Text(
                          _currentStep == 0 ? 'पुढे जा' : 'जतन करा',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
