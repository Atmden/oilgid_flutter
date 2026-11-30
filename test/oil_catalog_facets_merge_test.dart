import 'package:flutter_test/flutter_test.dart';
import 'package:oil_gid/features/oils/data/datasources/oil_api.dart';
import 'package:oil_gid/pages/oil_catalog_facets_merge.dart';

CatalogFacetOption _opt(int id, int count, {bool selected = false}) =>
    CatalogFacetOption(id: id, title: 'B$id', count: count, selected: selected);

List<int> _ids(List<CatalogFacetOption> items) =>
    items.map((e) => e.id).toList();

void main() {
  group('mergeFacetItems', () {
    test('после смены фильтров убирает устаревшие элементы ("36 из 16")', () {
      // Дозагружено 2 страницы брендов со старыми счётчиками.
      final previous = {
        'brand': [for (var id = 1; id <= 36; id++) _opt(id, 100 + id)],
      };
      // Выбрали OEM + ACEA: сервер вернул только 16 брендов.
      final freshIds = [3, 5, 8, 13, 21, 34, 2, 4, 6, 7, 9, 10, 11, 12, 14, 15];
      final fresh = {
        'brand': [for (final id in freshIds) _opt(id, 1)],
      };

      final merged = mergeFacetItems(previous, fresh)['brand']!;

      expect(merged, hasLength(16));
      expect(merged.every((e) => e.count == 1), isTrue);
      // Порядок ранее показанных сохраняется.
      expect(_ids(merged), [...freshIds]..sort());
    });

    test('выбранная опция не прыгает наверх, новые элементы идут в конец', () {
      final previous = {
        'brand': [_opt(1, 8), _opt(2, 86), _opt(3, 106)],
      };
      // Сервер продвигает выбранный id=3 в начало и добавляет новый id=9.
      final fresh = {
        'brand': [
          _opt(3, 106, selected: true),
          _opt(1, 8),
          _opt(9, 4),
          _opt(2, 86),
        ],
      };

      final merged = mergeFacetItems(previous, fresh)['brand']!;

      expect(_ids(merged), [1, 2, 3, 9]);
      expect(merged[2].selected, isTrue);
    });

    test('фасет, которого нет в ответе, убирается', () {
      final previous = {
        'brand': [_opt(1, 8)],
        'country': [_opt(56, 10)],
      };
      final fresh = {
        'brand': [_opt(1, 2)],
      };

      final merged = mergeFacetItems(previous, fresh);

      expect(merged.keys, ['brand']);
      expect(merged['brand']!.single.count, 2);
    });

    test('при смене поиска фасета берёт ответ как есть', () {
      final previous = {
        'oem': [_opt(1, 3), _opt(2, 2)],
        'brand': [_opt(10, 5), _opt(11, 6)],
      };
      final fresh = {
        'oem': [_opt(27, 24), _opt(26, 324)],
        'brand': [_opt(11, 1), _opt(10, 1)],
      };

      final merged = mergeFacetItems(previous, fresh, resetKey: 'oem');

      expect(_ids(merged['oem']!), [27, 26]);
      expect(_ids(merged['brand']!), [10, 11]);
    });
  });
}
