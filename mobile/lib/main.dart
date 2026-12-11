import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'design.dart';
import 'reader.dart';
import 'sign_in.dart';
import 'state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LocoApp());
}

class LocoApp extends StatefulWidget {
  const LocoApp({super.key});

  @override
  State<LocoApp> createState() => _LocoAppState();
}

class _LocoAppState extends State<LocoApp> {
  final state = AppState();

  @override
  void initState() {
    super.initState();
    unawaited(state.initialize());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, child) => MaterialApp(
      key: ValueKey(state.session?.account.id ?? 'signed-out'),
      title: appName,
      debugShowCheckedModeBanner: false,
      locale: Locale(state.locale),
      supportedLocales: const [Locale('en'), Locale('hi')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: tsdTheme,
      home: state.starting
          ? const SplashScreen()
          : state.session == null
          ? SignInScreen(state: state)
          : LibraryScreen(state: state),
    ),
  );
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: darkSystemUi.copyWith(
      systemNavigationBarColor: splashInk,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
    child: Scaffold(
      backgroundColor: splashInk,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const RailEmblem(size: 142),
              const SizedBox(height: 12),
              Text(
                appName,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
