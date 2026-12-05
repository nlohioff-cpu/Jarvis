import 'package:android_intent_plus/android_intent.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';

class ActionRouter {
  static const _ch = MethodChannel('jarvis/flashlight');

  static Future<void> run(Map<String, dynamic> a, {required Future<void> Function(String) speak}) async {
    final type = a['action'] as String?;
    try {
      switch (type) {
        case 'open_app':
          final intent = AndroidIntent(
            action: 'android.intent.action.MAIN',
            category: 'android.intent.category.LAUNCHER',
            package: a['package'] as String? ?? '',
          );
          await intent.launch();
          break;
        case 'open_url':
          await launchUrl(Uri.parse(a['url'] as String? ?? ''), mode: LaunchMode.externalApplication);
          break;
        case 'call':
          await launchUrl(Uri.parse('tel:${a['number'] ?? ''}'));
          break;
        case 'sms':
          final body = Uri.encodeComponent(a['body'] as String? ?? '');
          await launchUrl(Uri.parse('sms:${a['number'] ?? ''}?body=$body'));
          break;
        case 'search':
          final q = Uri.encodeComponent(a['query'] as String? ?? '');
          await launchUrl(Uri.parse('https://www.google.com/search?q=$q'), mode: LaunchMode.externalApplication);
          break;
        case 'flashlight':
          await _ch.invokeMethod('toggle', {'on': a['on'] as bool? ?? false});
          break;
      }
    } catch (e) {
      await speak('Action failed: $e');
    }
  }
}
