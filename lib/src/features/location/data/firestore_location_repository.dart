// lib/src/features/location/data/firestore_location_repository.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Repository contract expected by UI/logic.
/// All methods return List<Map<String, dynamic>> (strings only).
abstract class LocationRepository {
  Future<List<Map<String, dynamic>>> fetchStates();
  Future<List<Map<String, dynamic>>> fetchDistricts(String stateCode);
  Future<List<Map<String, dynamic>>> fetchTalukas(
    String stateCode,
    String districtCode,
  );
  Future<List<Map<String, dynamic>>> fetchMandis(String talukaCode);
}

class FirestoreLocationRepository implements LocationRepository {
  final FirebaseFirestore _firestore;

  FirestoreLocationRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<List<Map<String, dynamic>>> fetchStates() async {
    try {
      final snap =
          await _firestore
              .collection('state_master')
              .where('active', isEqualTo: true)
              .get();

      final list =
          snap.docs.map((d) {
            final data =
                d.data() as Map<String, dynamic>? ?? <String, dynamic>{};
            final code = (data['stateCode'] ?? d.id).toString();

            final nameEn =
                (data['stateNameEn'] ?? data['nameEn'] ?? '').toString();
            final nameMr =
                (data['stateNameMr'] ??
                        data['stateNameEn'] ??
                        data['nameMr'] ??
                        nameEn ??
                        code)
                    .toString();

            return <String, dynamic>{
              'code': code,
              'nameEn': nameEn,
              'nameMr': nameMr,
              'raw': data,
            };
          }).toList();

      // local sort by Marathi (fallback to English) so UI is stable
      list.sort(
        (a, b) => (a['nameMr'] ?? a['nameEn'] ?? '').toString().compareTo(
          (b['nameMr'] ?? b['nameEn'] ?? '').toString(),
        ),
      );

      return list;
    } catch (e, st) {
      debugPrint('❌ fetchStates() ERROR: $e\n$st');
      return <Map<String, dynamic>>[];
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchDistricts(String stateCode) async {
    try {
      final snap =
          await _firestore
              .collection('district_master')
              .where('stateCode', isEqualTo: stateCode)
              .where('active', isEqualTo: true)
              .get();

      final list =
          snap.docs.map((d) {
            final data =
                d.data() as Map<String, dynamic>? ?? <String, dynamic>{};
            final code = (data['districtCode'] ?? d.id).toString();

            final nameEn =
                (data['districtNameEn'] ??
                        data['nameEn'] ??
                        data['districtName'] ??
                        '')
                    .toString();
            final nameMr =
                (data['districtNameMr'] ??
                        data['districtNameEn'] ??
                        data['nameMr'] ??
                        nameEn ??
                        code)
                    .toString();

            return <String, dynamic>{
              'code': code,
              'nameEn': nameEn,
              'nameMr': nameMr,
              'stateCode': (data['stateCode'] ?? '').toString(),
              'raw': data,
            };
          }).toList();

      list.sort(
        (a, b) => (a['nameMr'] ?? a['nameEn'] ?? '').toString().compareTo(
          (b['nameMr'] ?? b['nameEn'] ?? '').toString(),
        ),
      );

      return list;
    } catch (e, st) {
      debugPrint('❌ fetchDistricts() ERROR: $e\n$st');
      return <Map<String, dynamic>>[];
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchTalukas(
    String stateCode,
    String districtCode,
  ) async {
    try {
      final snap =
          await _firestore
              .collection('taluka_master')
              .where('stateCode', isEqualTo: stateCode)
              .where('districtCode', isEqualTo: districtCode)
              .where('active', isEqualTo: true)
              .get();

      // Map documents to normalized items
      final mapped =
          snap.docs.map((d) {
            final data =
                (d.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
            final code = (data['talukaCode'] ?? d.id).toString();
            final nameEn =
                (data['talukaNameEn'] ??
                        data['nameEn'] ??
                        data['talukaName'] ??
                        '')
                    .toString();
            final nameMr =
                (data['talukaNameMr'] ??
                        data['talukaNameEn'] ??
                        data['nameMr'] ??
                        nameEn)
                    .toString();

            return <String, dynamic>{
              'code': code,
              'nameEn': nameEn,
              'nameMr': nameMr,
              'districtCode': (data['districtCode'] ?? '').toString(),
              'stateCode': (data['stateCode'] ?? '').toString(),
              'raw': data,
              // include docId for debugging if needed
              '_docId': d.id,
            };
          }).toList();

      // Dedupe by taluka code (preserve first occurrence)
      final Map<String, Map<String, dynamic>> uniqueByCode = {};
      for (final item in mapped) {
        final code = (item['code'] ?? '').toString();
        if (code.isEmpty) continue;
        if (!uniqueByCode.containsKey(code)) {
          uniqueByCode[code] = item;
        } else {
          // optional: if you prefer to prefer Marathi name if one doc lacks it,
          // merge simple fields here (example commented)
          // final existing = uniqueByCode[code]!;
          // if ((existing['nameMr'] ?? '').toString().trim().isEmpty &&
          //     (item['nameMr'] ?? '').toString().trim().isNotEmpty) {
          //   existing['nameMr'] = item['nameMr'];
          // }
        }
      }

      final list = uniqueByCode.values.toList();

      // Sort by Marathi name then English fallback so UI order is stable and Marathi-first
      list.sort(
        (a, b) => (a['nameMr'] ?? a['nameEn'] ?? '').toString().compareTo(
          (b['nameMr'] ?? b['nameEn'] ?? '').toString(),
        ),
      );

      return list;
    } catch (e, st) {
      debugPrint('❌ fetchTalukas() ERROR: $e\n$st');
      return <Map<String, dynamic>>[];
    }
  }

  /// Helper to normalize upbajarSamitis to List<String>
  /// Accepts several possible field names and types (List, String).
  List<String> _normalizeUpbajarSamitis(dynamic value) {
    try {
      if (value == null) return <String>[];

      if (value is List) {
        return value
            .map((e) => e?.toString() ?? '')
            .where((s) => s.trim().isNotEmpty)
            .map((s) => s.trim())
            .toList();
      }

      if (value is String) {
        return value
            .split(RegExp(r'[,\t\n;]+'))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }

      return <String>[];
    } catch (e, st) {
      debugPrint('⚠️ _normalizeUpbajarSamitis() error: $e\n$st');
      return <String>[];
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchMandis(String talukaCode) async {
    try {
      final snap =
          await _firestore
              .collection('mandi_master')
              .where('talukaCode', isEqualTo: talukaCode)
              .where('active', isEqualTo: true)
              .get();

      final list =
          snap.docs.map((d) {
            final data =
                d.data() as Map<String, dynamic>? ?? <String, dynamic>{};

            // possible names/addresses in your JSON:
            // mandiNameMr, mandiNameEn, address, upbajarSamitisArray, upbajarSamitis, upBajarSamitis

            final nameEn =
                (data['mandiNameEn'] ??
                        data['nameEn'] ??
                        data['mandiName'] ??
                        data['name'] ??
                        '')
                    .toString();

            // prefer Marathi name when available
            final nameMr =
                (data['mandiNameMr'] ??
                        data['nameMr'] ??
                        (data['mandiNameEn'] ?? nameEn))
                    .toString();

            // address field in your JSON is "address" (single field). We'll expose both addressEn/addressMr as the same fallback.
            final addressRaw =
                (data['address'] ??
                        data['mandiAddress'] ??
                        data['mandiAddressEn'] ??
                        data['mandiAddressMr'] ??
                        '')
                    .toString();
            final addressEn = addressRaw;
            final addressMr = addressRaw;

            // Normalize upbajar samitis from known field names
            final dynamic upRaw =
                data['upbajarSamitisArray'] ??
                data['upbajarSamitis'] ??
                data['upBajarSamitis'] ??
                data['upBajar'] ??
                data['subMarkets'] ??
                data['sub_markets'];
            final upbajarSamitis = _normalizeUpbajarSamitis(upRaw);

            return <String, dynamic>{
              'code': (data['mandiCode'] ?? d.id).toString(),
              'nameEn': nameEn,
              'nameMr': nameMr,
              'addressEn': addressEn,
              'addressMr': addressMr,
              'mainCropsEn': (data['mainCropsEn'] ?? '').toString(),
              'mainCropsMr': (data['mainCropsMr'] ?? '').toString(),
              'upbajarSamitis': upbajarSamitis, // List<String>
              'talukaCode': (data['talukaCode'] ?? '').toString(),
              'districtCode': (data['districtCode'] ?? '').toString(),
              'stateCode': (data['stateCode'] ?? '').toString(),
              'active': data['active'] ?? true,
              'raw': data,
            };
          }).toList();

      list.sort(
        (a, b) => (a['nameMr'] ?? a['nameEn'] ?? '').toString().compareTo(
          (b['nameMr'] ?? b['nameEn'] ?? '').toString(),
        ),
      );

      return list;
    } catch (e, st) {
      debugPrint('❌ fetchMandis() ERROR: $e\n$st');
      return <Map<String, dynamic>>[];
    }
  }
}
