import 'package:flutter/material.dart';

import 'data/store.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(AikidoApp(store: await Store.instance));
}
