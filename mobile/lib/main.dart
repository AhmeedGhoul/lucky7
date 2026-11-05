import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/env.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Env.requireApiBaseUrl(); // fail fast with a clear message if --dart-define is missing
  runApp(const ProviderScope(child: FinBardoApp()));
}
