import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_routes.dart';
import 'core/app_theme.dart';
import 'data/child_repository.dart';
import 'data/local_meal_repository.dart';
import 'features/meal/meal_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Child and staff screens are designed for a landscape tablet.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  final prefs = await SharedPreferences.getInstance();
  runApp(IWantMoreApp(prefs: prefs));
}

class IWantMoreApp extends StatelessWidget {
  const IWantMoreApp({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => MealController(
            mealRepository: LocalMealRepository(prefs),
            childRepository: const SeedChildRepository(),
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
      ),
    );
  }
}
