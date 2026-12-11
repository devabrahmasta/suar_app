/// Resolves a short alert headline from `potensi`, falling back when empty
/// or exceeding [maxLength] so long strings do not break the banner layout.
String resolveAlertHeadline(
  String potensi, {
  required String fallback,
  int maxLength = 40,
}) {
  final trimmed = potensi.trim();
  if (trimmed.isEmpty || trimmed.length > maxLength) {
    return fallback;
  }
  return trimmed.toUpperCase();
}

/// Returns true only when `potensi` indicates tsunami danger, excluding
/// BMKG's `"Tidak berpotensi tsunami"` phrasing.
bool isTsunamiPotensi(String potensi) {
  final normalized = potensi.toLowerCase();
  return normalized.contains('tsunami') &&
      !normalized.contains('tidak berpotensi');
}
