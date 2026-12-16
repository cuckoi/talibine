import 'package:estateapp/providers/auth_provider.dart';
import 'package:estateapp/providers/notification_service.dart';
import 'package:estateapp/screens/home.dart';
import 'package:estateapp/screens/login.dart';
import 'package:estateapp/ui_elements/form_style.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:estateapp/utils/open_listing.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..load()),
        // polls for new listings while someone is logged in
        ChangeNotifierProxyProvider<AuthProvider, NotificationService>(
          lazy: false,
          create: (_) => NotificationService(),
          update: (_, auth, service) =>
              service!..setUser(auth.isLoggedIn ? auth.username : null),
        ),
      ],
      child: const Estate(),
    ),
  );
}

class Estate extends StatelessWidget {
  const Estate({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Talibine',
      theme: appTheme(),
      home: const MyHomePage(),
    );
  }
}

class MyHomePage extends StatelessWidget {
  const MyHomePage({super.key});
  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<AuthProvider>().isLoggedIn;
    return loggedIn ? const Home() : const LoginPage();
  }
}
