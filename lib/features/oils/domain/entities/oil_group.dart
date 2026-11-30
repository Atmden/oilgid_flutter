import 'oil_country.dart';

/// Режим группировки каталога масел (`by` у `/oils/catalog/groups`).
enum OilGroupBy {
  brand('brand'),
  viscosity('viscosity');

  final String apiValue;
  const OilGroupBy(this.apiValue);

  /// Ключ фасета, которым масла группы фильтруются в `/oils/catalog`.
  String get facetKey => apiValue;
}

/// Группа каталога масел: бренд или вязкость (заголовок аккордеона).
class OilGroup {
  final OilGroupBy type;
  final int id;
  final String title;
  final String? logo;
  final int productsCount;
  final List<OilCountry> countries;

  const OilGroup({
    required this.type,
    required this.id,
    required this.title,
    required this.logo,
    required this.productsCount,
    this.countries = const [],
  });
}
