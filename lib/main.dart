import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/auth/welcome_gateway_screen.dart';
import 'screens/main_gaming_screen.dart';
import 'services/auth_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const ChessApp());
}

class ChessApp extends StatelessWidget {
  const ChessApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Grandmaster Chess',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF090D16),
        primaryColor: const Color(0xFF2ED573),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF2ED573),
          secondary: Color(0xFF45AAF2),
          surface: Color(0xFF131926),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF101622),
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthService(),
      builder: (context, _) {
        final auth = AuthService();
        if (auth.isLoading) {
          return const Scaffold(
            backgroundColor: Color(0xFF090D16),
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFF2ED573)),
            ),
          );
        }

        if (!auth.hasProfileStored) {
          return const WelcomeGatewayScreen();
        }

        return const MainGamingScreen();
      },
    );
  }
}
