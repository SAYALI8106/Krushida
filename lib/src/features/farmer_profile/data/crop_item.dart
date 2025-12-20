// lib/src/features/farmer_profile/data/crop_item.dart

class CropItem {
  final String code; // Stable ID (e.g. "soybean")
  final String label; // UI label (e.g. "सोयाबीन")

  const CropItem({required this.code, required this.label});
}
