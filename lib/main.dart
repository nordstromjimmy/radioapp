import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'app.dart';
import 'data/services/audio_handler.dart';

/// Globally accessible audio handler.
/// Initialised once here and provided via Riverpod.
late AudioHandler audioHandler;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');
  await Hive.initFlutter();

  // Initialise Hive — opens the app's documents directory automatically.
  await Hive.initFlutter();
  await Hive.openBox<Map>('favourites');
  await Hive.openBox<Map>('saved_tracks');

  // Initialise background audio service before the widget tree is built.
  audioHandler = await AudioService.init(
    builder: () => RadioAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.worldradio.app.audio',
      androidNotificationChannelName: 'World Radio',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  runApp(
    // ProviderScope is the Riverpod root — every provider lives here.
    ProviderScope(
      overrides: [audioHandlerProvider.overrideWithValue(audioHandler)],
      child: const WorldRadioApp(),
    ),
  );
}
