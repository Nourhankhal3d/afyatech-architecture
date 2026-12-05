import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_dependencies.dart';
import 'package:afyatech_architecture/app/app_theme.dart';
import 'package:afyatech_architecture/app/role_router.dart';

/// Needs a Firebase project configured for each platform (google-services.json /
/// GoogleService-Info.plist or `flutterfire configure`); the platform folders are not part of
/// this architecture repository.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(AfyaTechApp(dependencies: AppDependencies()));
}

class AfyaTechApp extends StatelessWidget {
  const AfyaTechApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) => AppScope(
        dependencies: dependencies,
        child: MaterialApp(
          title: 'AfyaTech',
          theme: buildAppTheme(),
          debugShowCheckedModeBanner: false,
          home: const RoleRouter(),
        ),
      );
}
