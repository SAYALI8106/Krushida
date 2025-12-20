import 'package:cloud_firestore/cloud_firestore.dart';
import 'crop_item.dart';
import 'crop_repository.dart';

class FirestoreCropRepository implements CropRepository {
  final FirebaseFirestore _db;
  FirestoreCropRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  @override
  Future<List<CropItem>> fetchCrops({String languageCode = 'mr'}) async {
    Query query = _db
        .collection('crop_master') // ✅ FIXED
        .where('active', isEqualTo: true);

    // SAFE CHECK for "order" field
    try {
      final testSnap = await _db.collection('crop_master').limit(1).get();

      if (testSnap.docs.isNotEmpty) {
        final firstData = testSnap.docs.first.data() as Map<String, dynamic>;
        if (firstData.containsKey('order')) {
          query = query.orderBy('order');
        }
      }
    } catch (_) {}

    final snap = await query.get();

    final List<CropItem> list =
        snap.docs.map((d) {
          final data = d.data() as Map<String, dynamic>;

          final label =
              (languageCode == 'en')
                  ? (data['cropNameEn'] ?? '').toString()
                  : (data['cropNameMr'] ?? '').toString();

          return CropItem(
            code: (data['cropCode'] ?? d.id).toString(),
            label: label,
          );
        }).toList();

    list.sort((a, b) => a.label.compareTo(b.label));
    return list;
  }
}
