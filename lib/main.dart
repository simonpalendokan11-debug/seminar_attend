
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/auth/login_page.dart';
import 'theme/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Pilih alamat Firebase Emulator berdasarkan perangkat.
  // Android Emulator: 10.0.2.2
  // HP fisik melalui USB Reverse: 127.0.0.1
  const useUsbReverse = bool.fromEnvironment(
    'USE_USB_REVERSE',
    defaultValue: false,
  );

  final emulatorHost = useUsbReverse
      ? '127.0.0.1'
      : '10.0.2.2';

  debugPrint('Firebase Emulator host: $emulatorHost');

  // Firebase Emulator hanya digunakan dalam mode debug.
  if (!const bool.fromEnvironment('dart.vm.product')) {

    // Authentication Emulator
    await FirebaseAuth.instance.useAuthEmulator(
      emulatorHost,
      9099,
      automaticHostMapping: false,
    );

    // Firestore Emulator
    FirebaseFirestore.instance.useFirestoreEmulator(
      emulatorHost,
      8080,
      automaticHostMapping: false,
    );

    // Cloud Functions Emulator
    FirebaseFunctions.instance.useFunctionsEmulator(
      emulatorHost,
      5001,
      automaticHostMapping: false,
    );

  }

  runApp(const SeminarAttendApp());
}

class SeminarAttendApp extends StatelessWidget {
  const SeminarAttendApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SeminarAttend',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
        ),
        useMaterial3: true,
      ),
      home: const LoginPage(),
      routes: {
        '/login': (context) => const LoginPage(),
      },
    );
  }
}
