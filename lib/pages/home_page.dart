import 'package:material_ui/material_ui.dart';
import 'package:oil_gid/includes/NavigationDrawer.dart';
import 'package:oil_gid/includes/car_info_card.dart';
import 'package:oil_gid/includes/main_app_bar.dart';
import 'package:oil_gid/includes/notification_bell.dart';
import 'package:oil_gid/includes/oil_catalog_card.dart';
import 'package:oil_gid/includes/shops_catalog_card.dart';
import 'package:oil_gid/includes/add_car_request_card.dart';
import 'package:oil_gid/includes/garage_card.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: Navigationdrawer(),
      appBar: MainAppBar(
        title: 'OIL ГИД',
        actions: const [NotificationBell()],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: const [
              CarInfoCard(),
              SizedBox(height: 16),
              // SelectOilCard(),
              // SizedBox(height: 16),
              OilCatalogCard(),
              SizedBox(height: 16),
              ShopsCatalogCard(),
              SizedBox(height: 16),
              GarageCard(),
              SizedBox(height: 16),
              AddCarRequestCard(),
              SizedBox(height: 16),
              // QuickActions(),
            ],
          ),
        ),
      ),
    );
  }
}
