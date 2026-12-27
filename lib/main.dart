import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'app.dart';
import 'constants/app_licenses.dart';
import 'services/app_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerAppThirdPartyLicenses();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  await AppInfoMetadata.loadFromPlatform();
  await AppServices.init();
  runApp(const PlateApp());
}
