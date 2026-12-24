import 'package:material_ui/material_ui.dart';

import 'push.dart';
import 'screens/splash.dart';
import 'state.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Session.instance.restore();
  await Cart.instance.restore();
  runApp(const Prix2GrosApp());
}

class Prix2GrosApp extends StatelessWidget {
  const Prix2GrosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Prix2Gros',
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: messengerKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: p2gBg,
        colorScheme: ColorScheme.fromSeed(seedColor: p2gRed, primary: p2gRed),
        appBarTheme: const AppBarTheme(centerTitle: false, backgroundColor: p2gRed, foregroundColor: Colors.white),
      ),
      // Android 15 affiche l'application bord à bord : on réserve la place des boutons du téléphone.
      builder: (context, child) => ColoredBox(color: Colors.white, child: SafeArea(top: false, child: child!)),
      home: const SplashScreen(),
    );
  }
}
