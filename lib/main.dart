// lib/main.dart
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'data/arke_repository.dart';
import 'data/media_store.dart';
import 'data/mood_repository.dart';
import 'data/theme_repository.dart';
import 'providers/repository_providers.dart';
import 'providers/theme_provider.dart';
import 'screens/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();
  await Hive.initFlutter();

  final media = MediaStore();
  final arkERepository = await ArkERepository.open(media);
  final moodRepository = await MoodRepository.open();
  final themeRepository = await ThemeRepository.open();

  runApp(
    EasyLocalization(
      supportedLocales: const [
        Locale('en'),
        Locale('fa'),
        Locale('de'),
        Locale('ar'),
        Locale('tr'),
        Locale('ja'),
        Locale('ko'),
        Locale('zh'),
        Locale('hi'),
      ],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      child: ProviderScope(
        overrides: [
          mediaStoreProvider.overrideWithValue(media),
          arkERepositoryProvider.overrideWithValue(arkERepository),
          moodRepositoryProvider.overrideWithValue(moodRepository),
          themeRepositoryProvider.overrideWithValue(themeRepository),
        ],
        child: const ArkEApp(),
      ),
    ),
  );
}

class ArkEApp extends ConsumerWidget {
  const ArkEApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTheme = ref.watch(activeThemeProvider);
    final brightness = activeTheme.isDark ? Brightness.dark : Brightness.light;

    return MaterialApp(
      title: 'ARK-E',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      theme: ThemeData(
        useMaterial3: true,
        brightness: brightness,
        scaffoldBackgroundColor: activeTheme.bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: activeTheme.accent,
          brightness: brightness,
          surface: activeTheme.bg2,
        ),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
      ),
      home: const AppShell(),
    );
  }
}
