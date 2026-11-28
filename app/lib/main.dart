import 'package:flutter/material.dart';

import 'core/session.dart';
import 'core/theme.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  session.restore();
  runApp(const TiffinApp());
}

class TiffinApp extends StatelessWidget {
  const TiffinApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Tiffin',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            if (!session.ready) {
              return const Scaffold(body: Center(child: CircularProgressIndicator(strokeWidth: 2.4)));
            }
            // Keyed by user so the shell rebuilds fresh after logout/login.
            return session.user == null
                ? const LoginScreen()
                : HomeShell(key: ValueKey(session.user!.id));
          },
        ),
      );
}
