import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_routes.dart';
import 'core/app_theme.dart';
import 'core/services/firebase_connection.dart';
import 'core/services/tts_service.dart';
import 'data/child_repository.dart';
import 'data/food_repository.dart';
import 'data/local_meal_repository.dart';
import 'data/meal_repository.dart';
import 'features/meal/meal_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Child and staff screens are designed for a landscape tablet.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  final prefs = await SharedPreferences.getInstance();
  // In the background: the first screen never waits for Firebase.
  unawaited(FirebaseConnection.connect());
  runApp(IWantMoreApp(prefs: prefs));
}

class IWantMoreApp extends StatelessWidget {
  const IWantMoreApp({super.key, required this.prefs, this.tts, this.clock});

  final SharedPreferences prefs;

  /// Injected in tests; the real Android TTS engine otherwise.
  final TtsService? tts;

  /// Injected in tests; the real time otherwise.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<TtsService>(create: (_) => tts ?? FlutterTtsService()),
        Provider<FoodRepository>(create: (_) => const SeedFoodRepository()),
        // One instance of each repository, shared by the meal flow and the
        // kitchen dashboard.
        Provider<MealRepository>(create: (_) => LocalMealRepository(prefs)),
        Provider<ChildRepository>(create: (_) => const SeedChildRepository()),
        ChangeNotifierProvider(
          create: (context) => MealController(
            mealRepository: context.read<MealRepository>(),
            childRepository: context.read<ChildRepository>(),
            clock: clock,
          ),
        ),
      ],
      child: MaterialApp(
        title: 'אני רוצה עוד',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        // Hebrew UI, right-to-left everywhere.
        locale: const Locale('he'),
        supportedLocales: const [Locale('he')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        initialRoute: AppRoutes.home,
        routes: AppRoutes.table,
        onGenerateRoute: AppRoutes.onGenerateRoute,
      ),
    );
  }
}
