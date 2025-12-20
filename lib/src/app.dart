import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:krushida/src/core/theme/app_theme.dart';

import 'package:krushida/src/features/auth/data/auth_repository.dart';
import 'package:krushida/src/features/auth/application/auth_controller.dart';
import 'package:krushida/src/features/splash/presentation/splash_page.dart';
//import 'package:krushida/src/features/home/presentation/home_page.dart';

import 'features/farmer_profile/data/mock_crop_repository.dart';
import 'features/farmer_profile/application/crop_controller.dart';

class KrushidaApp extends StatelessWidget {
  const KrushidaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>(create: (_) => AuthRepository()),
        ChangeNotifierProvider<AuthController>(
          create: (context) => AuthController(context.read<AuthRepository>()),
        ),

        ChangeNotifierProvider<CropController>(
          create:
              (_) => CropController(
                cropRepository:
                    MockCropRepository(), // later swap to FirestoreCropRepository()
              )..loadCrops(languageCode: 'mr'),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Krushida',
        theme: buildAppTheme(),
        home: const SplashPage(), // 👈 FIRST SCREEN NOW
      ),
    );
  }
}
