import '../../domain/entities/oil_group.dart';
import 'oil_country_model.dart';

class OilGroupModel extends OilGroup {
  const OilGroupModel({
    required super.type,
    required super.id,
    required super.title,
    required super.logo,
    required super.productsCount,
    super.countries,
  });

  factory OilGroupModel.fromJson(Map<String, dynamic> json) {
    final logo = json['logo']?.toString() ?? '';
    return OilGroupModel(
      type: json['type'] == OilGroupBy.viscosity.apiValue
          ? OilGroupBy.viscosity
          : OilGroupBy.brand,
      id: json['id'] is int ? json['id'] as int : 0,
      title: json['title']?.toString() ?? '',
      logo: logo.isEmpty ? null : logo,
      productsCount: json['products_count'] is int
          ? json['products_count'] as int
          : 0,
      countries: OilCountryModel.fromJsonList(json['countries']),
    );
  }

  static List<OilGroup> fromJsonList(dynamic data) {
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(OilGroupModel.fromJson)
        // группы без id (у каталога масел не бывает) не раскрыть через фильтр
        .where((group) => group.id != 0)
        .toList();
  }
}
