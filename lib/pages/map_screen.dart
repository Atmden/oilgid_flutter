import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:oil_gid/core/api/app_api.dart';
import 'package:oil_gid/core/location/app_location_service.dart';
import 'package:oil_gid/core/utils/navigation_launcher.dart';
import 'package:oil_gid/core/utils/yandex_map_utils.dart';
import 'package:oil_gid/features/oils/domain/entities/oil_item.dart';
import 'package:oil_gid/features/oils/presentation/providers/oil_provider.dart';
import 'package:oil_gid/features/oils/presentation/widgets/oil_gallery.dart';
import 'package:oil_gid/features/shops/data/repositories/shop_repository_impl.dart';
import 'package:oil_gid/features/shops/domain/entities/shop.dart';
import 'package:oil_gid/features/shops/domain/entities/shop_details.dart';
import 'package:oil_gid/features/shops/presentation/shop_route_args.dart';
import 'package:oil_gid/features/shops/presentation/widgets/shop_gallery.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:yandex_mapkit/yandex_mapkit.dart';
import 'package:oil_gid/features/oils/presentation/widgets/oil_approvals_group.dart';

String _formatPrice(double price) {
  final s = price.truncate().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(' ');
    buf.write(s[i]);
  }
  return buf.toString();
}

class MapScreen extends ConsumerStatefulWidget {
  final List<Shop> shops;

  const MapScreen({super.key, required this.shops});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final mapControllerCompleter = Completer<YandexMapController>();
  final Map<int, BitmapDescriptor> _clusterIconCache = {};
  final _shopRepository = ShopRepositoryImpl(AppApi().shopModelApi);

  static const int _clusterMinZoom = 13;
  static const double _clusterRadius = 60;

  AppLatLong? _userLocation;
  BitmapDescriptor? _userLocationIcon;

  // Кластеры добавляем только после onMapCreated: если передать их сразу,
  // нативный yandex_mapkit (iOS) вызывает onClusterAdded раньше, чем
  // Dart-контроллер повесит обработчик канала, получает
  // FlutterMethodNotImplemented и падает на `result as! [String: Any]`.
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    _fetchCurrentLocation().ignore();
    _buildUserLocationIcon();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Карта')),
      body: YandexMap(
        mapObjects: [
          if (_mapReady)
            ClusterizedPlacemarkCollection(
              mapId: const MapObjectId('shops_cluster'),
              radius: _clusterRadius,
              minZoom: _clusterMinZoom,
              placemarks: widget.shops
                  .where((shop) => shop.lat != null && shop.lng != null)
                  .map(
                    (shop) => PlacemarkMapObject(
                      mapId: MapObjectId('shop_${shop.id}'),
                      point: Point(latitude: shop.lat!, longitude: shop.lng!),
                      opacity: 1,
                      onTap: (_, __) => _showShopBottomSheet(shop),
                      icon: PlacemarkIcon.single(
                        PlacemarkIconStyle(
                          image: BitmapDescriptor.fromAssetImage(
                            'assets/marker.png',
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onClusterAdded: (self, cluster) async {
                final icon = await _getClusterIcon(cluster.size);
                return cluster.copyWith(
                  appearance: cluster.appearance.copyWith(
                    icon: PlacemarkIcon.single(
                      PlacemarkIconStyle(
                        anchor: const Offset(0.5, 0.5),
                        image: icon,
                      ),
                    ),
                  ),
                );
              },
            ),
          if (_userLocation != null && _userLocationIcon != null)
            PlacemarkMapObject(
              mapId: const MapObjectId('user_location'),
              point: Point(
                latitude: _userLocation!.lat,
                longitude: _userLocation!.lng,
              ),
              zIndex: 100,
              opacity: 1,
              consumeTapEvents: true,
              onTap: (_, __) => _showUserLocationTooltip(),
              icon: PlacemarkIcon.single(
                PlacemarkIconStyle(
                  image: _userLocationIcon!,
                  anchor: const Offset(0.5, 0.5),
                ),
              ),
            ),
        ],
        onMapCreated: (controller) {
          mapControllerCompleter.complete(controller);
          if (mounted) setState(() => _mapReady = true);
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Location
  // ---------------------------------------------------------------------------

  Future<void> _fetchCurrentLocation() async {
    const defLocation = AqtobeLocation();
    AppLatLong location;

    try {
      final position = await AppLocationService.instance.ensureLocation();
      location = position == null
          ? defLocation
          : AppLatLong(lat: position.latitude, lng: position.longitude);
    } catch (_) {
      location = defLocation;
    }

    if (mounted) {
      setState(() {
        _userLocation = location;
      });
    }

    _moveToCurrentLocation(location);
  }

  Future<void> _buildUserLocationIcon() async {
    const double size = 80;
    const center = Offset(size / 2, size / 2);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    canvas.drawCircle(center, size / 2, Paint()..color = const Color(0x334285F4));
    canvas.drawCircle(center, size / 3, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      size / 3 - 6,
      Paint()..color = const Color(0xFF4285F4),
    );

    final image = await recorder.endRecording().toImage(
      size.toInt(),
      size.toInt(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final icon = BitmapDescriptor.fromBytes(bytes!.buffer.asUint8List());

    if (!mounted) return;
    setState(() {
      _userLocationIcon = icon;
    });
  }

  void _showUserLocationTooltip() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Это я, я здесь'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _moveToCurrentLocation(AppLatLong appLatLong) async {
    (await mapControllerCompleter.future).moveCamera(
      animation: const MapAnimation(type: MapAnimationType.linear, duration: 1),
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: Point(latitude: appLatLong.lat, longitude: appLatLong.lng),
          zoom: 12,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Cluster icon
  // ---------------------------------------------------------------------------

  Future<BitmapDescriptor> _getClusterIcon(int size) async {
    final cached = _clusterIconCache[size];
    if (cached != null) return cached;

    const double iconSize = 120;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    final paint = Paint()..color = const Color(0xFFE74C3C);
    canvas.drawCircle(
      const Offset(iconSize / 2, iconSize / 2),
      iconSize / 2,
      paint,
    );

    final textPainter = TextPainter(
      text: TextSpan(
        text: size.toString(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 48,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    textPainter.paint(
      canvas,
      Offset(
        (iconSize - textPainter.width) / 2,
        (iconSize - textPainter.height) / 2,
      ),
    );

    final image = await recorder.endRecording().toImage(
      iconSize.toInt(),
      iconSize.toInt(),
    );

    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final bitmap = BitmapDescriptor.fromBytes(bytes!.buffer.asUint8List());

    _clusterIconCache[size] = bitmap;
    return bitmap;
  }

  // ---------------------------------------------------------------------------
  // Bottom sheet
  // ---------------------------------------------------------------------------

  void _showShopBottomSheet(Shop shop) {
    Future<ShopDetails> detailsFuture = _shopRepository.getShopDetails(
      shopId: shop.id,
    );
    final product = ref.read(selectedOilProvider);
    final productImages = product?.resolveImages() ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: DraggableScrollableSheet(
            initialChildSize: 0.5,
            minChildSize: 0.3,
            maxChildSize: 0.95,
            expand: false,
            builder: (context, scrollController) {
              return StatefulBuilder(
                builder: (context, setModalState) {
                  return FutureBuilder<ShopDetails>(
                    future: detailsFuture,
                    builder: (context, snapshot) {
                      final details = snapshot.data;
                      final shopName = _resolvedText(details?.name, shop.name);
                      final address = _resolvedText(details?.address, shop.address);
                      final workingHours = _resolvedOptional(
                        details?.workingHours,
                        shop.workingHours,
                      );
                      final phone = _resolvedOptional(details?.phone, shop.phone);
                      final email = _resolvedOptional(details?.email, shop.email);
                      final website = _resolvedOptional(
                        details?.website,
                        shop.website,
                      );
                      final routeLat = details?.lat ?? shop.lat;
                      final routeLng = details?.lng ?? shop.lng;
                      final canBuildRoute = NavigationLauncher.canBuildRoute(
                        lat: routeLat,
                        lng: routeLng,
                      );
                      final gallery = details?.gallery ?? const <ShopGalleryImage>[];

                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                          children: [
                            Center(
                              child: Container(
                                width: 36,
                                height: 4,
                                margin: const EdgeInsets.only(bottom: 16),
                                decoration: BoxDecoration(
                                  color: Colors.grey[400],
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                            if (snapshot.connectionState == ConnectionState.waiting &&
                                !snapshot.hasData)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 12),
                                child: Center(child: CircularProgressIndicator()),
                              ),
                            if (snapshot.hasError && !snapshot.hasData)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'Не удалось загрузить данные магазина',
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () {
                                        setModalState(() {
                                          detailsFuture = _shopRepository
                                              .getShopDetails(shopId: shop.id);
                                        });
                                      },
                                      child: const Text('Повторить'),
                                    ),
                                  ],
                                ),
                              ),
                            if (gallery.isNotEmpty) ...[
                              const Text(
                                'Фотографии магазина',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ShopGallery(gallery: gallery),
                              const SizedBox(height: 12),
                            ],
                            Text(
                              shopName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),

                            _infoRow('Адрес', address, 'address'),
                            _infoRow(
                              'Режим работы',
                              workingHours,
                              'working_hours',
                            ),
                            _infoRow('Телефон', phone, 'phone'),
                            _infoRow('Email', email, 'email'),
                            _infoRow('Сайт', website, 'website'),

                            if (shop.prices.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(
                                      width: 90,
                                      child: Text(
                                        'Цены:',
                                        style: TextStyle(fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: shop.prices
                                            .map((p) => Text(
                                                  p.price != null
                                                      ? '${p.label} — ${_formatPrice(p.price!)} ₸'
                                                      : p.label,
                                                ))
                                            .toList(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            if (shop.distanceM != null)
                              _infoRow('Расстояние', '${shop.distanceM} м', 'distance'),

                            Column(
                              children: [
                                const SizedBox(height: 12),
                                const Text(
                                  'Товар который вы смотрели',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  product?.title ?? 'Нет данных',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.blueAccent,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                OilGallery(images: productImages),
                                const SizedBox(height: 8),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 12),
                                const Text(
                                  'Характеристики',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                InfoRow(
                                  label: 'Бренд',
                                  value: product?.brandTitle ?? '',
                                ),
                                InfoRow(
                                  label: 'Вязкость/Тип масла',
                                  value: product?.viscosityTitle ?? '',
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Допуски',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (product?.specification != null)
                                  ApprovalsGroup(
                                    title: 'ACEA',
                                    values: product!.specification!.aceas,
                                  ),
                                if (product?.specification != null)
                                  ApprovalsGroup(
                                    title: 'API',
                                    values: product!.specification!.apis,
                                  ),
                                if (product?.specification != null)
                                  ApprovalsGroup(
                                    title: 'Допуски и спецификации',
                                    values: product!.specification!.oemApprovals,
                                  ),
                                if (product?.specification != null)
                                  ApprovalsGroup(
                                    title: 'ILSAC',
                                    values: product!.specification!.ilsacs,
                                  ),
                                const SizedBox(height: 12),
                                if (product?.description != null)
                                  const Text(
                                    'Описание',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                if (product?.description != null)
                                  Text(
                                    product!.description,
                                    style: const TextStyle(fontSize: 14),
                                    textAlign: TextAlign.justify,
                                  ),
                                const SizedBox(height: 12),
                              ],
                            ),

                            const SizedBox(height: 12),
                            if (canBuildRoute) ...[
                              ElevatedButton(
                                onPressed: () => NavigationLauncher.openRoute(
                                  context: this.context,
                                  shopName: shopName,
                                  lat: routeLat,
                                  lng: routeLng,
                                ),
                                child: const Text('Проложить маршрут'),
                              ),
                              const SizedBox(height: 8),
                            ],
                            OutlinedButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                                Navigator.of(this.context).pushNamed(
                                  '/shop',
                                  arguments: ShopPageInput.fromShop(shop),
                                );
                              },
                              child: const Text('Открыть магазин'),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  String _resolvedText(String? primary, String fallback) {
    final normalizedPrimary = primary?.trim() ?? '';
    if (normalizedPrimary.isNotEmpty) return normalizedPrimary;
    return fallback;
  }

  String? _resolvedOptional(String? primary, String? fallback) {
    final normalizedPrimary = primary?.trim() ?? '';
    if (normalizedPrimary.isNotEmpty) return normalizedPrimary;
    final normalizedFallback = fallback?.trim() ?? '';
    return normalizedFallback.isEmpty ? null : normalizedFallback;
  }

  // ---------------------------------------------------------------------------
  // Info row
  // ---------------------------------------------------------------------------

  Widget _infoRow(String label, String? value, String? type) {
    if (value == null || value.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    void open(String uri) => launchUrl(Uri.parse(uri));

    Widget row(Widget child) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 90,
              child: Text(
                '$label:',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
            Expanded(child: child),
          ],
        ),
      );
    }

    switch (type) {
      case 'phone':
        final phone = value.replaceAll(' ', '');
        return row(
          GestureDetector(
            onTap: () => open('tel:$phone'),
            child: Text(
              phone,
              style: const TextStyle(
                color: Colors.blue,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        );

      case 'email':
        return row(
          GestureDetector(
            onTap: () => open('mailto:$value'),
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.blue,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        );

      case 'website':
        return row(
          GestureDetector(
            onTap: () => open(value),
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.blue,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        );
    }

    return row(Text(value));
  }
}
