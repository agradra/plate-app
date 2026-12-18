import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'app.dart';
import 'services/app_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  await AppServices.init();
  runApp(const PlateApp());
}
