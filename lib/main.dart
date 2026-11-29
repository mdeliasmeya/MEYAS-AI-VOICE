import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() {
  runApp(const MeyasAiApp());
}

class MeyasAiApp extends StatelessWidget {
  const MeyasAiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "MEYA'S AI",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF071426),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF159DFF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const VoiceHomePage(),
    );
  }
}

class VoiceHomePage extends StatefulWidget {
  const VoiceHomePage({super.key});

  @override
  State<VoiceHomePage> createState() => _VoiceHomePageState();
}

class _VoiceHomePageState extends State<VoiceHomePage> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _listening = false;
  String _recognizedText = 'Tap the microphone and speak';
  String _language = 'bn_BD';

  Future<void> _startListening() async {
    final available = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) setState(() => _listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );

    if (!available) {
      setState(() => _recognizedText = 'Speech recognition is unavailable');
      return;
    }

    setState(() => _listening = true);
    await _speech.listen(
      localeId: _language,
      onResult: (result) {
        setState(() => _recognizedText = result.recognizedWords);
      },
    );
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    if (mounted) setState(() => _listening = false);
  }

  Future<void> _speakSample() async {
    await _tts.setLanguage(_language == 'bn_BD' ? 'bn-BD' : 'en-US');
    await _tts.speak(
      _language == 'bn_BD'
          ? 'আমি মেয়াস এ আই। আপনাকে কীভাবে সাহায্য করতে পারি?'
          : 'I am MEYA’S AI. How can I help you?',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("MEYA'S AI"),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) => setState(() => _language = value),
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'bn_BD', child: Text('বাংলা')),
              PopupMenuItem(value: 'en_US', child: Text('English')),
            ],
            icon: const Icon(Icons.language),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Your Personal Voice Assistant',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
              const SizedBox(height: 42),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: _listening ? 190 : 170,
                height: _listening ? 190 : 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF0D3155),
                  border: Border.all(
                    color: _listening
                        ? const Color(0xFF38C8FF)
                        : const Color(0xFF167DD0),
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF159DFF)
                          .withValues(alpha: _listening ? 0.35 : 0.15),
                      blurRadius: 35,
                      spreadRadius: 8,
                    ),
                  ],
                ),
                child: Icon(
                  _listening ? Icons.graphic_eq : Icons.mic_none_rounded,
                  size: 76,
                  color: const Color(0xFF65D5FF),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                _listening ? 'Listening...' : 'Say something to MEYA',
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF10243A),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  _recognizedText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, height: 1.5),
                ),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed:
                          _listening ? _stopListening : _startListening,
                      icon: Icon(_listening ? Icons.stop : Icons.mic),
                      label: Text(_listening ? 'Stop' : 'Speak'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _speakSample,
                      icon: const Icon(Icons.volume_up),
                      label: const Text('Test voice'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'Wake word “Hey MEYA” will be added in the Android background-service milestone.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
