import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:oil_gid/core/api/app_api.dart';
import 'package:oil_gid/features/oils/data/datasources/oil_api.dart';
import 'package:oil_gid/features/oils/domain/entities/oil_country.dart';
import 'package:oil_gid/features/oils/domain/entities/oil_group.dart';
import 'package:oil_gid/features/oils/domain/entities/oil_item.dart';
import 'package:oil_gid/features/oils/presentation/oil_route_args.dart';
import 'package:oil_gid/features/oils/presentation/providers/oil_provider.dart';
import 'package:oil_gid/features/oils/presentation/widgets/country_flag.dart';
import 'package:oil_gid/pages/oil_catalog_filters_page.dart';
import 'package:oil_gid/themes/app_colors.dart';

/// Режим отображения каталога: аккордеоны по брендам / вязкости или плоский список.
enum _CatalogMode {
  brand('По брендам', OilGroupBy.brand),
  viscosity('По вязкости', OilGroupBy.viscosity),
  list('Одним списком', null);

  final String label;
  final OilGroupBy? groupBy;
  const _CatalogMode(this.label, this.groupBy);
}

/// Подгруженные масла одной раскрытой группы (постранично через /oils/catalog).
class _GroupItemsState {
  final List<OilItem> items = [];
  int page = 0;
  bool hasMore = true;
  bool isLoading = false;
  bool hasError = false;
}

class OilCatalogPage extends ConsumerStatefulWidget {
  const OilCatalogPage({super.key});

  @override
  ConsumerState<OilCatalogPage> createState() => _OilCatalogPageState();
}

class _OilCatalogPageState extends ConsumerState<OilCatalogPage> {
  static const int _searchDebounceMs = 400;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final List<OilItem> _items = [];
  Timer? _searchDebounceTimer;
  int _currentPage = 1;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _error;
  CatalogFilterState _filterState = const CatalogFilterState();
  _CatalogMode _mode = _CatalogMode.brand;
  final List<OilGroup> _groups = [];
  final Map<int, _GroupItemsState> _groupItems = {};
  final Set<int> _expandedGroupIds = {};
  bool _isGroupsLoading = false;
  String? _groupsError;
  // Растёт при смене режима/фильтров/поиска: ответы старых запросов отбрасываются.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _searchController.text = _filterState.search ?? '';
    _scrollController.addListener(_onScroll);
    _reload();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _searchFocusNode.unfocus();
    _searchFocusNode.dispose();
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _unfocusSearch() {
    if (_searchFocusNode.hasFocus) {
      _searchFocusNode.unfocus();
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  String? _normalizeSearch(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) return null;
    return normalized;
  }

  void _onScroll() {
    if (_mode != _CatalogMode.list) return;
    if (!_hasMore || _isLoadingMore || _isLoading) return;
    final max = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    if (current >= max - 200) {
      _loadNextPage();
    }
  }

  Future<void> _loadFirstPage() async {
    if (_isLoading) return;
    setState(() {
      _error = null;
      _isLoading = true;
      _items.clear();
      _currentPage = 1;
      _hasMore = true;
    });
    try {
      final result = await AppApi().oilApi.getOilsCatalog(
        page: 1,
        selectedFacetIds: _filterState.selectedFacetIds,
        sort: _filterState.sort,
        search: _filterState.search,
      );
      if (mounted) {
        setState(() {
          _items.addAll(result.items);
          _hasMore = result.hasMore;
          _currentPage = 1;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadNextPage() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    final nextPage = _currentPage + 1;
    try {
      final result = await AppApi().oilApi.getOilsCatalog(
        page: nextPage,
        selectedFacetIds: _filterState.selectedFacetIds,
        sort: _filterState.sort,
        search: _filterState.search,
      );
      if (mounted) {
        setState(() {
          _items.addAll(result.items);
          _hasMore = result.hasMore;
          _currentPage = nextPage;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  /// Перезагрузка данных текущего режима (смена режима, фильтров или поиска).
  Future<void> _reload() async {
    _generation++;
    if (_mode == _CatalogMode.list) {
      await _loadFirstPage();
    } else {
      await _loadGroups();
    }
  }

  Future<void> _loadGroups() async {
    final groupBy = _mode.groupBy;
    if (groupBy == null) return;
    final generation = _generation;
    setState(() {
      _groupsError = null;
      _isGroupsLoading = true;
      _groups.clear();
      _groupItems.clear();
      _expandedGroupIds.clear();
    });
    try {
      final groups = await AppApi().oilApi.getOilsCatalogGroups(
        by: groupBy,
        selectedFacetIds: _filterState.selectedFacetIds,
        search: _filterState.search,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _groups.addAll(groups);
        _isGroupsLoading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _groupsError = e.toString();
        _isGroupsLoading = false;
      });
    }
  }

  /// Следующая страница масел группы: фасет группы заменяется на её id,
  /// остальные фильтры, поиск и сортировка — как у каталога.
  Future<void> _loadGroupPage(OilGroup group) async {
    final state = _groupItems.putIfAbsent(group.id, _GroupItemsState.new);
    if (state.isLoading || !state.hasMore) return;
    final generation = _generation;
    setState(() {
      state.isLoading = true;
      state.hasError = false;
    });
    try {
      final result = await AppApi().oilApi.getOilsCatalog(
        page: state.page + 1,
        selectedFacetIds: {
          ..._filterState.selectedFacetIds,
          group.type.facetKey: [group.id],
        },
        sort: _filterState.sort,
        search: _filterState.search,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        state.items.addAll(result.items);
        state.page++;
        state.hasMore = result.hasMore;
        state.isLoading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        state.isLoading = false;
        state.hasError = true;
      });
    }
  }

  void _toggleGroup(OilGroup group) {
    _unfocusSearch();
    if (_expandedGroupIds.contains(group.id)) {
      setState(() => _expandedGroupIds.remove(group.id));
      return;
    }
    setState(() => _expandedGroupIds.add(group.id));
    final state = _groupItems[group.id];
    if (state == null || (state.items.isEmpty && state.hasError)) {
      _groupItems.remove(group.id);
      _loadGroupPage(group);
    }
  }

  void _setMode(_CatalogMode mode) {
    if (mode == _mode) return;
    _unfocusSearch();
    setState(() => _mode = mode);
    _reload();
  }

  void _openOil(OilItem item) {
    _unfocusSearch();
    ref.read(selectedOilProvider.notifier).state = item;
    Navigator.pushNamed(
      context,
      '/oil_details',
      arguments: OilDetailsInput.fromItem(
        item,
        highlightApprovalIds: _selectedApprovalIds(),
      ),
    );
  }

  /// Допуски из фильтра, которые карточка масла умеет подсветить.
  Map<String, Set<int>> _selectedApprovalIds() {
    const approvalFacetKeys = ['acea', 'api', 'oem', 'ilsac'];
    return {
      for (final key in approvalFacetKeys)
        if (_filterState.selectedFacetIds[key]?.isNotEmpty ?? false)
          key: _filterState.selectedFacetIds[key]!.toSet(),
    };
  }

  Future<void> _applyFilters(CatalogFilterState nextState) async {
    if (!mounted) return;
    setState(() => _filterState = nextState);
    final nextSearch = nextState.search ?? '';
    if (_searchController.text != nextSearch) {
      _searchController.text = nextSearch;
      _searchController.selection = TextSelection.collapsed(
        offset: nextSearch.length,
      );
    }
    _items.clear();
    _currentPage = 1;
    _hasMore = true;
    await _reload();
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounceTimer?.cancel();
    _searchDebounceTimer = Timer(
      const Duration(milliseconds: _searchDebounceMs),
      () async {
        if (!mounted) return;
        final nextSearch = _normalizeSearch(value);
        final currentSearch = _normalizeSearch(_filterState.search ?? '');
        if (nextSearch == currentSearch) return;

        setState(() {
          _filterState = _filterState.copyWith(
            search: nextSearch,
            clearSearch: nextSearch == null,
          );
        });
        await _reload();
      },
    );
  }

  void _clearSearch() {
    if (_searchController.text.isEmpty) return;
    _searchController.clear();
    _onSearchChanged('');
  }

  Future<void> _openFilters() async {
    _unfocusSearch();
    final result = await Navigator.push<CatalogFilterState>(
      context,
      MaterialPageRoute(
        builder: (_) => OilCatalogFiltersPage(initialState: _filterState),
      ),
    );
    if (result == null) return;
    await _applyFilters(result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Каталог масел'),
        actions: [
          TextButton.icon(
            onPressed: _openFilters,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.tune, color: Colors.white),
                if (_filterState.selectedFiltersCount > 0)
                  Positioned(
                    right: -8,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_filterState.selectedFiltersCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            label: const Text('Фильтры', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSearchField(),
            _buildModeChips(),
            Expanded(
              child: _mode == _CatalogMode.list
                  ? _buildBody()
                  : _buildGroupsBody(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Поиск масла по названию',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Очистить',
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close),
                ),
          border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          isDense: true,
        ),
        onChanged: _onSearchChanged,
      ),
    );
  }

  Widget _buildModeChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          for (final mode in _CatalogMode.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(mode.label),
                selected: _mode == mode,
                onSelected: (_) => _setMode(mode),
                selectedColor: AppColors.primary,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.border),
                showCheckmark: false,
                labelStyle: TextStyle(
                  color: _mode == mode ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyResult() {
    final hasSearch = _normalizeSearch(_filterState.search ?? '') != null;
    return Center(
      child: Text(
        hasSearch
            ? 'Ничего не найдено'
            : 'По выбранным фильтрам ничего не найдено',
      ),
    );
  }

  Widget _buildLoadError(VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Не удалось загрузить каталог',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Повторить')),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupsBody() {
    if (_isGroupsLoading && _groups.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_groupsError != null && _groups.isEmpty) {
      return _buildLoadError(_reload);
    }
    if (_groups.isEmpty) return _buildEmptyResult();
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: _groups.length,
      separatorBuilder: (_, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final group = _groups[index];
        return _OilGroupCard(
          key: ValueKey('${group.type.apiValue}-${group.id}'),
          group: group,
          expanded: _expandedGroupIds.contains(group.id),
          itemsState: _groupItems[group.id],
          onToggle: () => _toggleGroup(group),
          onLoadMore: () => _loadGroupPage(group),
          onOilTap: _openOil,
        );
      },
    );
  }

  Widget _buildBody() {
    if (_isLoading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _items.isEmpty) {
      return _buildLoadError(() {
        setState(() => _error = null);
        _loadFirstPage();
      });
    }
    if (_items.isEmpty) return _buildEmptyResult();
    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _items.length + (_isLoadingMore ? 1 : 0),
      separatorBuilder: (_, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == _items.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final item = _items[index];
        return _OilCatalogTile(item: item, onTap: () => _openOil(item));
      },
    );
  }
}

class _OilCatalogTile extends StatelessWidget {
  final OilItem item;
  final VoidCallback onTap;
  // Внутри карточки группы — без собственной рамки
  final bool embedded;

  const _OilCatalogTile({
    required this.item,
    required this.onTap,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[];
    if (item.brandTitle.isNotEmpty) subtitleParts.add(item.brandTitle);
    if (item.viscosityTitle.isNotEmpty) subtitleParts.add(item.viscosityTitle);
    final subtitle = subtitleParts.join(' • ');
    final previewUrl = item.images.isNotEmpty ? item.images.first : item.thumb;

    final tile = ListTile(
      onTap: onTap,
      leading: previewUrl.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Container(
                  color: Colors.white,
                  alignment: Alignment.center,
                  child: CachedNetworkImage(
                    imageUrl: previewUrl,
                    fit: BoxFit.contain,
                    placeholder: (context, url) =>
                        const SizedBox(width: 24, height: 24),
                    errorWidget: (context, url, error) =>
                        const Icon(Icons.oil_barrel),
                  ),
                ),
              ),
            )
          : const Icon(Icons.oil_barrel),
      title: Text(
        item.title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      subtitle: Row(
        children: [
          Flexible(
            child: Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
          for (final country in item.brand?.countries ?? const <OilCountry>[])
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: CountryFlag(
                flagUrl: country.flagUrl,
                flagEmoji: country.flagEmoji,
                height: 12,
              ),
            ),
        ],
      ),
    );
    if (embedded) return tile;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: tile,
    );
  }
}

/// «Ассортимент: N позиций» со склонением.
String _assortmentLabel(int count) {
  final mod10 = count % 10;
  final mod100 = count % 100;
  final String word;
  if (mod10 == 1 && mod100 != 11) {
    word = 'позиция';
  } else if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    word = 'позиции';
  } else {
    word = 'позиций';
  }
  return 'Ассортимент: $count $word';
}

/// Карточка-аккордеон группы: логотип бренда (или вязкость), счётчик, масла группы при раскрытии.
class _OilGroupCard extends StatelessWidget {
  final OilGroup group;
  final bool expanded;
  final _GroupItemsState? itemsState;
  final VoidCallback onToggle;
  final VoidCallback onLoadMore;
  final ValueChanged<OilItem> onOilTap;

  const _OilGroupCard({
    super.key,
    required this.group,
    required this.expanded,
    required this.itemsState,
    required this.onToggle,
    required this.onLoadMore,
    required this.onOilTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  _buildLeading(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                group.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            for (final country in group.countries)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: CountryFlag(
                                  flagUrl: country.flagUrl,
                                  flagEmoji: country.flagEmoji,
                                  height: 12,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _assortmentLabel(group.productsCount),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: const Icon(Icons.expand_more),
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ..._buildItems(),
        ],
      ),
    );
  }

  Widget _buildLeading() {
    const size = 48.0;
    if (group.type == OilGroupBy.viscosity) {
      return const SizedBox(
        width: size,
        height: size,
        child: Icon(Icons.water_drop_outlined, color: AppColors.primary),
      );
    }
    final placeholder = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        group.title.isNotEmpty ? group.title.characters.first : '?',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
    );
    final logo = group.logo;
    if (logo == null) return placeholder;
    return SizedBox(
      width: size,
      height: size,
      child: CachedNetworkImage(
        imageUrl: logo,
        fit: BoxFit.contain,
        placeholder: (context, url) => const SizedBox.shrink(),
        errorWidget: (context, url, error) => placeholder,
      ),
    );
  }

  List<Widget> _buildItems() {
    final state = itemsState;
    final items = state?.items ?? const <OilItem>[];
    return [
      const Divider(height: 1, color: AppColors.divider),
      for (final item in items)
        _OilCatalogTile(
          item: item,
          onTap: () => onOilTap(item),
          embedded: true,
        ),
      if (state == null || state.isLoading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (state.hasError)
        TextButton(
          onPressed: onLoadMore,
          child: const Text('Не удалось загрузить. Повторить'),
        )
      else if (state.hasMore)
        TextButton(onPressed: onLoadMore, child: const Text('Показать ещё')),
    ];
  }
}
