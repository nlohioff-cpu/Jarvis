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
