import 'package:flutter_test/flutter_test.dart';
import 'package:suar_app/core/utils/alert_text_utils.dart';
import 'package:suar_app/features/ews_ai/domain/gempa_model.dart';

void main() {
  group('isTsunamiPotensi', () {
    test('returns false for Tidak berpotensi tsunami', () {
      expect(isTsunamiPotensi('Tidak berpotensi tsunami'), isFalse);
      expect(isTsunamiPotensi('TIDAK BERPOTENSI TSUNAMI'), isFalse);
    });

    test('returns true when tsunami potential is indicated', () {
      expect(isTsunamiPotensi('Berpotensi tsunami'), isTrue);
      expect(
        isTsunamiPotensi('Berpotensi TSUNAMI untuk diteruskan pada masyarakat'),
        isTrue,
      );
    });

    test('returns false for unrelated or empty strings', () {
      expect(isTsunamiPotensi(''), isFalse);
      expect(isTsunamiPotensi('Gempa dirasakan'), isFalse);
    });
  });

  group('resolveAlertHeadline', () {
    test('uses fallback when empty or over maxLength', () {
      expect(
        resolveAlertHeadline('   ', fallback: 'PERINGATAN GEMPA'),
        'PERINGATAN GEMPA',
      );
      expect(
        resolveAlertHeadline(
          'Peringatan gempa bumi dan potensi gelombang tinggi yang sangat panjang sekali',
          fallback: 'POTENSI TSUNAMI',
          maxLength: 40,
        ),
        'POTENSI TSUNAMI',
      );
    });

    test('uppercases valid short headline', () {
      expect(
        resolveAlertHeadline('Berpotensi tsunami', fallback: 'FALLBACK'),
        'BERPOTENSI TSUNAMI',
      );
    });
  });

  group('GempaModel', () {
    test('parses backend GeoJSON epicenter to lat,lng string', () {
      final model = GempaModel.fromBackendJson({
        'alertTime': '2026-03-31T14:15:20.000Z',
        'magnitude': 6.8,
        'depth': '15 km',
        'wilayah': 'Selatan Jawa',
        'potensi': 'Berpotensi tsunami',
        'epicenter': {
          'type': 'Point',
          'coordinates': [110.36, -8.12],
        },
      });

      expect(model.coordinates, '-8.12,110.36');
      expect(model.magnitude, '6.8');
      expect(model.kedalaman, '15 km');
    });
  });
}
