import 'package:oil_gid/features/oils/data/datasources/oil_api.dart';

/// Слияние свежего ответа фасетов с уже показанными элементами при полной
/// перезагрузке (выбор опции, смена фильтров, поиск).
///
/// Ранее известные элементы сохраняют свой порядок (чтобы только что
/// выбранная опция не "прыгала" наверх — сервер продвигает выбранные на
/// первую страницу), но берутся данные из свежего ответа. Элементы, которых
/// в свежем ответе нет, отбрасываются: после смены фильтров их count устарел,
/// иначе в списке висят бренды со старыми счётчиками ("Показано 36 из 16").
/// Фасеты, которых нет в ответе (сервер скрывает пустой country), убираются.
///
/// [resetKey] — фасет, у которого изменился текст поиска: его элементы
/// берутся из ответа как есть, без учёта прежнего порядка.
Map<String, List<CatalogFacetOption>> mergeFacetItems(
  Map<String, List<CatalogFacetOption>> previous,
  Map<String, List<CatalogFacetOption>> fresh, {
  String? resetKey,
}) {
  final merged = <String, List<CatalogFacetOption>>{};
  fresh.forEach((key, freshItems) {
    final previousItems = previous[key] ?? const <CatalogFacetOption>[];
    if (key == resetKey || previousItems.isEmpty) {
      merged[key] = List<CatalogFacetOption>.from(freshItems);
      return;
    }
    final freshById = {for (final item in freshItems) item.id: item};
    final kept = <CatalogFacetOption>[
      for (final old in previousItems)
        if (freshById.containsKey(old.id)) freshById[old.id]!,
    ];
    final previousIds = previousItems.map((e) => e.id).toSet();
    kept.addAll(freshItems.where((item) => !previousIds.contains(item.id)));
    merged[key] = kept;
  });
  return merged;
}
