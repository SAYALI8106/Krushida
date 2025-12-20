import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class MasterDataUploader {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> upload() async {
    print("🚀 Upload started...");

    // LOAD JSON FILE
    final String rawJson =
        await rootBundle.loadString("assets/data/krushida_master_data.json");
    final Map<String, dynamic> jsonData = json.decode(rawJson);

    await _uploadCollection("state_master", jsonData["state_master"], "stateCode");
    await _uploadCollection("district_master", jsonData["district_master"], "districtCode");
    await _uploadCollection("taluka_master", jsonData["taluka_master"], "talukaCode");
    await _uploadCollection("mandi_master", jsonData["mandi_master"], "mandiCode");

    print("✅ All master data uploaded successfully!");
  }

  Future<void> _uploadCollection(String collectionName, List<dynamic> list, String idField) async {
    print("⬆️ Uploading $collectionName (${list.length} items)...");

    final batch = _db.batch();

    for (final item in list) {
      final Map<String, dynamic> data = Map<String, dynamic>.from(item);
      final String id = data[idField].toString();

      final docRef = _db.collection(collectionName).doc(id);
      batch.set(docRef, data, SetOptions(merge: true));
    }

    await batch.commit();

    print("✔ Uploaded: $collectionName");
  }
}
