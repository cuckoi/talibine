import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:estateapp/providers/auth_provider.dart';
import 'package:estateapp/screens/home.dart';
import 'package:estateapp/screens/login.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => AuthProvider()..load(),
      child: const Estate(),
    ),
  );
}

class Estate extends StatelessWidget {
  const Estate({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Talibine',
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const MyHomePage(title: 'Talibine'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});
  final String title;
  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<AuthProvider>().isLoggedIn;
    return loggedIn ? const Home() : const LoginPage();
  }
}
