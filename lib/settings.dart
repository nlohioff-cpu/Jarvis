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
