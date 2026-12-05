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
