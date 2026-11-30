import 'package:flutter_test/flutter_test.dart';
import 'package:oil_gid/features/oils/data/models/oil_group_model.dart';
import 'package:oil_gid/features/oils/domain/entities/oil_group.dart';

void main() {
  test('парсит группы /oils/catalog/groups', () {
    final groups = OilGroupModel.fromJsonList([
      {
        'type': 'brand',
        'id': 6,
        'title': 'CASTROL',
        'logo': 'https://oilgid.kz/storage/27/logo.svg',
        'products_count': 36,
        'countries': [
          {
            'id': 77,
            'iso2': 'GB',
            'title': 'Великобритания',
            'flag_url': 'https://oilgid.kz/flags/gb.png',
            'flag_emoji': '🇬🇧',
          },
        ],
      },
      {
        'type': 'viscosity',
        'id': 2,
        'title': '5W-30',
        'logo': null,
        'products_count': 1099,
      },
      // группа без id не раскрыть фильтром — отбрасывается
      {'type': 'viscosity', 'id': null, 'title': 'Без вязкости'},
    ]);

    expect(groups, hasLength(2));
    expect(groups[0].type, OilGroupBy.brand);
    expect(groups[0].productsCount, 36);
    expect(groups[0].countries.single.iso2, 'GB');
    expect(groups[1].type, OilGroupBy.viscosity);
    expect(groups[1].logo, isNull);
    expect(groups[1].countries, isEmpty);
    expect(OilGroupBy.viscosity.facetKey, 'viscosity');
  });
}
