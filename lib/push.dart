import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'screens/my_lists.dart';
import 'state.dart';
import 'ui.dart';

final navigatorKey = GlobalKey<NavigatorState>();
final messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Identifiants publics de l'application dans Firebase (ils sont présents dans tout APK).
const _firebase = FirebaseOptions(
  apiKey: 'AIzaSyDxNwcUUanZLlRpTfxQNlbuDeIQEfxs7Zw',
  appId: '1:174291742374:android:bcafa991e409c7439ace67',
  messagingSenderId: '174291742374',
  projectId: 'prix2gros-4e8d4',
);

bool _started = false;

/// Demande l'autorisation, enregistre le téléphone et ouvre les notifications touchées.
Future<void> startPush() async {
  if (_started) return;
  _started = true;
  try {
    await Firebase.initializeApp(options: _firebase);
    final fm = FirebaseMessaging.instance;
    await fm.requestPermission();
    fm.onTokenRefresh.listen((_) => _register());
    Session.instance.addListener(_register);
    await _register();
    FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n == null) return;
      messengerKey.currentState?.showSnackBar(SnackBar(
        backgroundColor: p2gText,
        duration: const Duration(seconds: 6),
        content: Text('${n.title ?? ''}\n${n.body ?? ''}'),
        action: SnackBarAction(label: 'Voir', textColor: const Color(0xFFFFC048), onPressed: _openList),
      ));
    });
    FirebaseMessaging.onMessageOpenedApp.listen((_) => _openList());
    if (await fm.getInitialMessage() != null) _openList();
  } catch (_) {
    // Sans services Google, l'application fonctionne sans notifications.
    _started = false;
  }
}

Future<void> _register() async {
  if (!Session.instance.isLoggedIn) return;
  try {
    final t = await FirebaseMessaging.instance.getToken();
    if (t != null) await Api.instance.post('auth.php', {'action': 'save_push_token', 'fcm_token': t});
  } catch (_) {}
}

void _openList() {
  if (!Session.instance.isLoggedIn) return;
  navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
}
