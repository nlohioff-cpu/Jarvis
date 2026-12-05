set -e
mkdir -p lib .github/workflows

cat > pubspec.yaml <<'EOF'
name: jarvis
description: Jarvis voice assistant
publish_to: 'none'
version: 1.0.0+1

environment:
  sdk: ">=3.3.0 <4.0.0"

dependencies:
  flutter:
    sdk: flutter
  google_generative_ai: ^0.4.6
  speech_to_text: ^7.0.0
  flutter_tts: ^4.0.2
  permission_handler: ^11.3.1
  android_intent_plus: ^5.1.0
  url_launcher: ^6.3.0
  shared_preferences: ^2.3.2
  cupertino_icons: ^1.0.8

flutter:
  uses-material-design: true
EOF

cat > lib/main.dart <<'EOF'
import 'package:flutter/material.dart';
import 'gemini_service.dart';
import 'voice_service.dart';
import 'settings.dart';
import 'action_router.dart';

void main() => runApp(const JarvisApp());

class JarvisApp extends StatelessWidget {
  const JarvisApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Jarvis',
      theme: ThemeData(brightness: Brightness.dark, colorSchemeSeed: Colors.cyan, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<_Msg> _messages = [];
  final TextEditingController _controller = TextEditingController();
  final VoiceService _voice = VoiceService();
  final ScrollController _scroll = ScrollController();
  bool _busy = false;
  String? _apiKey;

  @override
  void initState() {
    super.initState();
    _loadKey();
    _voice.init();
  }

  Future<void> _loadKey() async {
    final key = await Settings.loadKey();
    setState(() => _apiKey = key);
    if (key == null || key.isEmpty) _openSettings();
  }

  Future<void> _openSettings() async {
    final key = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
    if (key != null) setState(() => _apiKey = key);
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty || _apiKey == null) return;
    setState(() { _messages.add(_Msg(text, true)); _busy = true; });
    _controller.clear();
    _scrollDown();
    try {
      final reply = await GeminiService.ask(_apiKey!, text);
      final spoken = reply['text'] as String? ?? '';
      final action = reply['action'] as Map<String, dynamic>?;
      setState(() => _messages.add(_Msg(spoken, false)));
      _scrollDown();
      await _voice.speak(spoken);
      if (action != null && action.isNotEmpty) {
        await ActionRouter.run(action, speak: _voice.speak);
      }
    } catch (e) {
      setState(() => _messages.add(_Msg('error: $e', false)));
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _listen() async {
    final ok = await _voice.start();
    if (!ok) { setState(() => _messages.add(_Msg('mic permission needed', false))); return; }
    await Future.delayed(const Duration(seconds: 5));
    final text = await _voice.stop();
    if (text.isNotEmpty) await _send(text);
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('JARVIS'), actions: [
        IconButton(icon: const Icon(Icons.settings), onPressed: _openSettings),
      ]),
      body: Column(children: [
        Expanded(child: ListView.builder(
          controller: _scroll, padding: const EdgeInsets.all(12), itemCount: _messages.length,
          itemBuilder: (_, i) {
            final m = _messages[i];
            return Align(
              alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: m.mine ? Colors.cyan.shade900 : Colors.grey.shade900, borderRadius: BorderRadius.circular(12)),
                child: Text(m.text),
              ),
            );
          },
        )),
        if (_busy) const LinearProgressIndicator(),
        SafeArea(child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Expanded(child: TextField(
              controller: _controller,
              decoration: const InputDecoration(hintText: 'type or tap mic...', border: OutlineInputBorder(), isDense: true),
              onSubmitted: _send,
            )),
            const SizedBox(width: 8),
            IconButton.filled(icon: const Icon(Icons.send), onPressed: _busy ? null : () => _send(_controller.text)),
            const SizedBox(width: 8),
            IconButton.filledTonal(icon: const Icon(Icons.mic), onPressed: _busy ? null : _listen),
          ]),
        )),
      ]),
    );
  }
}

class _Msg {
  final String text;
  final bool mine;
  _Msg(this.text, this.mine);
}
EOF

cat > lib/settings.dart <<'EOF'
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';

class Settings {
  static const _kKey = 'gemini_api_key';
  static Future<String?> loadKey() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kKey);
  }
  static Future<void> saveKey(String k) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kKey, k);
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _c = TextEditingController();
  @override
  void initState() {
    super.initState();
    Settings.loadKey().then((v) => setState(() => _c.text = v ?? ''));
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Gemini API Key'),
          const SizedBox(height: 8),
          TextField(controller: _c, obscureText: true,
            decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'AIza...')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              await Settings.saveKey(_c.text.trim());
              if (mounted) Navigator.pop(context, _c.text.trim());
            },
            child: const Text('Save'),
          ),
        ]),
      ),
    );
  }
}
EOF

cat > lib/gemini_service.dart <<'EOF'
import 'dart:convert';
import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  static const _system = '''
You are Jarvis, a phone voice assistant. Reply in Bengali or English matching the user.
Return STRICT JSON only: {"text":"<spoken reply>","action":{...}}
action is empty {} if no device command. Allowed actions:
{"action":"open_app","package":"com.whatsapp"}
{"action":"open_url","url":"https://..."}
{"action":"call","number":"017..."}
{"action":"sms","number":"017...","body":"..."}
{"action":"search","query":"..."}
{"action":"flashlight","on":true}
No prose outside JSON.''';

  static Future<Map<String, dynamic>> ask(String key, String prompt) async {
    final model = GenerativeModel(
      model: 'gemini-2.0-flash',
      apiKey: key,
      systemInstruction: Content.system(_system),
      generationConfig: GenerationConfig(responseMimeType: 'application/json'),
    );
    final res = await model.generateContent([Content.text(prompt)]);
    final raw = res.text ?? '{"text":"","action":{}}';
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return {"text": raw, "action": {}};
    }
  }
}
EOF

cat > lib/voice_service.dart <<'EOF'
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter_tts/flutter_tts.dart';

class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _ready = false;
  String _last = '';

  Future<void> init() async {
    _ready = await _stt.initialize(onResult: (r) => _last = r.recognizedWords);
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.5);
  }

  Future<bool> start() async {
    if (!_ready) _ready = await _stt.initialize(onResult: (r) => _last = r.recognizedWords);
    if (!_ready) return false;
    _last = '';
    await _stt.listen(partialResults: true);
    return true;
  }

  Future<String> stop() async {
    await _stt.stop();
    return _last.trim();
  }

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    await _tts.stop();
    await _tts.speak(text);
  }
}
EOF

cat > lib/action_router.dart <<'EOF'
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
EOF

cat > .github/workflows/build.yml <<'EOF'
name: Build Jarvis APK
on:
  push:
    branches: [ main ]
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: 'temurin'
          java-version: '17'
      - uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.24.0'
          channel: 'stable'
      - name: Scaffold if missing
        run: |
          if [ ! -d android ]; then
            flutter create --org com.chef --project-name jarvis --platforms=android .
          fi
      - run: flutter pub get
      - name: Patch permissions
        run: |
          python3 - <<'PY'
          import re
          p='android/app/src/main/AndroidManifest.xml'
          s=open(p).read()
          perms='''    <uses-permission android:name="android.permission.INTERNET"/>
              <uses-permission android:name="android.permission.RECORD_AUDIO"/>
              <uses-permission android:name="android.permission.CALL_PHONE"/>
              <uses-permission android:name="android.permission.SEND_SMS"/>
              <uses-permission android:name="android.permission.FLASHLIGHT"/>
          '''
          if 'RECORD_AUDIO' not in s:
              s=re.sub(r'(<manifest[^>]*>)', r'\1\n'+perms, s, count=1)
          open(p,'w').write(s)
          PY
      - run: flutter build apk --release --split-per-abi
      - uses: actions/upload-artifact@v4
        with:
          name: jarvis-apk
          path: build/app/outputs/flutter-apk/*.apk
      - uses: softprops/action-gh-release@v2
        if: github.ref == 'refs/heads/main'
        with:
          tag_name: build-${{ github.run_number }}
          files: build/app/outputs/flutter-apk/*.apk
EOF

echo "=== সব ফাইল তৈরি ==="
find . -type f -not -path './.git/*' | sort
