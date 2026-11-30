import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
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
  static const String _apiUrl = 'https://meyas-ai-voice.onrender.com/chat';

  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _messageController = TextEditingController();
  XFile? _selectedImage;
  String _mode = 'general';
  bool _listening = false;
  bool _thinking = false;
  bool _wakeMode = false;
  bool _wakeTriggered = false;
  String _recognizedText = 'মাইক্রোফোনে চাপ দিয়ে কথা বলুন';
  String _answer = '';
  String _language = 'bn_BD';
  List<Map<String, String>> _conversationHistory = [];
  List<String> _notes = [];

  @override
  void dispose() {
    _messageController.dispose();
    _speech.stop();
    _tts.stop();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadMemory();
    _loadNotes();
  }

  Future<void> _loadMemory() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('meya_conversation_memory');
    if (saved == null || saved.isEmpty) return;
    try {
      final decoded = jsonDecode(saved) as List<dynamic>;
      if (!mounted) return;
      setState(() {
        _conversationHistory = decoded
            .whereType<Map>()
            .map((item) => Map<String, String>.from(item))
            .toList()
            .take(12)
            .toList();
      });
    } catch (_) {
      await prefs.remove('meya_conversation_memory');
    }
  }

  Future<void> _loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('meya_notes') ?? [];
    if (!mounted) return;
    setState(() => _notes = saved);
  }

  Future<void> _saveNotes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('meya_notes', _notes);
  }

  Future<void> _openNotes() async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) => AlertDialog(
          title: const Text('MEYA নোট'),
          content: SizedBox(
            width: double.maxFinite,
            height: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'নতুন নোট লিখুন',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: _notes.isEmpty
                      ? const Text('এখনো কোনো নোট নেই।')
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: _notes.length,
                          itemBuilder: (context, index) => ListTile(
                            dense: true,
                            title: Text(_notes[index]),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                setState(() => _notes.removeAt(index));
                                await _saveNotes();
                                refreshDialog(() {});
                              },
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('বন্ধ'),
            ),
            FilledButton(
              onPressed: () async {
                final note = controller.text.trim();
                if (note.isEmpty) return;
                setState(() => _notes.insert(0, note));
                await _saveNotes();
                controller.clear();
                refreshDialog(() {});
              },
              child: const Text('নোট সংরক্ষণ'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  Future<void> _saveMemory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'meya_conversation_memory',
      jsonEncode(_conversationHistory.take(12).toList()),
    );
  }

  Future<void> _clearMemory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('meya_conversation_memory');
    if (!mounted) return;
    setState(() => _conversationHistory.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('MEYA-এর কথোপকথনের স্মৃতি মুছে দেওয়া হয়েছে')),
    );
  }

  Future<void> _startListening() async {
    if (_thinking) return;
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
      if (mounted) {
        setState(() => _recognizedText = 'Speech recognition is unavailable');
      }
      return;
    }

    if (mounted) {
      setState(() {
        _listening = true;
        _answer = '';
      });
    }
    await _speech.listen(
      localeId: _language,
      onResult: (result) {
        if (!mounted) return;
        setState(() => _recognizedText = result.recognizedWords);
        if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
          _askMeya(result.recognizedWords.trim());
        }
      },
    );
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    if (mounted) setState(() => _listening = false);
  }

  Future<void> _toggleWakeWord() async {
    if (_wakeMode) {
      setState(() {
        _wakeMode = false;
        _wakeTriggered = false;
        _listening = false;
        _recognizedText = 'Wake word বন্ধ করা হয়েছে';
      });
      await _speech.stop();
      return;
    }

    setState(() {
      _wakeMode = true;
      _wakeTriggered = false;
      _recognizedText = '“Hey MEYA” বলুন';
      _answer = '';
    });
    await _startWakeWordListening();
  }

  Future<void> _startWakeWordListening() async {
    if (!_wakeMode || _wakeTriggered || !mounted) return;

    final available = await _speech.initialize(
      onStatus: (status) {
        if ((status == 'done' || status == 'notListening') &&
            _wakeMode &&
            !_wakeTriggered &&
            mounted) {
          Future.delayed(const Duration(milliseconds: 700), () {
            if (_wakeMode && !_wakeTriggered && mounted) {
              _startWakeWordListening();
            }
          });
        }
      },
      onError: (_) {
        if (mounted && _wakeMode) {
          setState(() => _recognizedText = 'মাইক্রোফোন/স্পিচ অনুমতি পরীক্ষা করুন');
        }
      },
    );

    if (!available || !_wakeMode || !mounted) return;

    setState(() => _listening = true);
    await _speech.listen(
      localeId: 'en_US',
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      onResult: (result) async {
        if (!mounted || !_wakeMode || _wakeTriggered) return;
        final heard = result.recognizedWords.trim();
        setState(() => _recognizedText = heard);
        final lower = heard.toLowerCase();
        const wakePhrases = [
          'hey meya', 'hey mia', 'hey maya', 'hey mea',
          'হেই মেয়া', 'হে মেয়া', 'এই মেয়া'
        ];
        final matched = wakePhrases.firstWhere(
          (phrase) => lower.contains(phrase.toLowerCase()),
          orElse: () => '',
        );

        if (matched.isNotEmpty) {
          _wakeTriggered = true;
          await _speech.stop();
          if (!mounted) return;
          final command = heard
              .replaceFirst(
                RegExp(RegExp.escape(matched), caseSensitive: false),
                '',
              )
              .replaceAll(',', '')
              .trim();
          setState(() {
            _listening = false;
            _recognizedText = command.isEmpty
                ? 'জি, বলুন। আমি শুনছি...'
                : command;
          });
          if (command.isNotEmpty) {
            await _askMeya(command);
          } else {
            await Future.delayed(const Duration(milliseconds: 400));
            await _listenForCommand();
          }
        }
      },
    );
  }

  Future<void> _listenForCommand() async {
    if (!mounted || !_wakeMode) return;
    final available = await _speech.initialize();
    if (!available) return;
    setState(() => _listening = true);
    await _speech.listen(
      localeId: _language,
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 4),
      onResult: (result) {
        if (!mounted) return;
        setState(() => _recognizedText = result.recognizedWords);
        if (result.finalResult && result.recognizedWords.trim().isNotEmpty) {
          _askMeya(result.recognizedWords.trim());
        }
      },
    );
  }

  Future<bool> _handleOfflineCommand(String message) async {
    final q = message.toLowerCase().trim();
    String? reply;

    if (q.contains('সময়') || q.contains('সময়') || q.contains('কটা বাজে') ||
        q.contains('time') || q.contains('what time')) {
      final now = DateTime.now();
      final hh = now.hour.toString().padLeft(2, '0');
      final mm = now.minute.toString().padLeft(2, '0');
      reply = _language == 'bn_BD' ? 'এখন সময় ' + hh + ' টা ' + mm + ' মিনিট।' : 'The time is ' + hh + ':' + mm + '.';
    } else if (q.contains('তারিখ') || q.contains('আজ কত') || q.contains('date') || q.contains('today')) {
      final now = DateTime.now();
      reply = _language == 'bn_BD'
          ? 'আজ ' + now.day.toString() + '-' + now.month.toString() + '-' + now.year.toString() + '।'
          : 'Today is ' + now.month.toString() + '/' + now.day.toString() + '/' + now.year.toString() + '.';
    } else if (q.contains('তোমার নাম') || q.contains('তুমি কে') || q.contains('your name') || q.contains('who are you')) {
      reply = _language == 'bn_BD' ? 'আমি MEYA’S AI, আপনার বাংলা ও ইংরেজি ভয়েস অ্যাসিস্ট্যান্ট।' : 'I am MEYA’S AI, your Bengali and English voice assistant.';
    } else if (q.contains('সাহায্য') || q == 'help' || q.contains('কি করতে পারো') || q.contains('what can you do')) {
      reply = _language == 'bn_BD'
          ? 'ইন্টারনেট ছাড়া সময়, তারিখ ও নিজের পরিচয় বলতে পারি। AI প্রশ্নের উত্তর দিতে ইন্টারনেট প্রয়োজন।'
          : 'Offline I can tell the time, date, and my name. AI answers need an internet connection.';
    } else if (q.contains('বন্ধ করো') || q.contains('চুপ করো') || q.contains('stop speaking') || q.contains('be quiet')) {
      await _tts.stop();
      if (mounted) setState(() => _answer = _language == 'bn_BD' ? 'ঠিক আছে।' : 'Okay.');
      return true;
    }

    if (reply == null) return false;
    if (!mounted) return true;
    setState(() => _answer = reply!);
    await _tts.setLanguage(_language == 'bn_BD' ? 'bn-BD' : 'en-US');
    await _tts.speak(reply);
    return true;
  }


  Future<void> _pickImage() async {
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 1600,
      );
      if (image != null && mounted) {
        setState(() {
          _selectedImage = image;
          _mode = 'image';
          _recognizedText = 'ছবি নির্বাচন করা হয়েছে। ছবিটি সম্পর্কে প্রশ্ন লিখুন বা বলুন।';
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ছবি নির্বাচন করা যায়নি। আবার চেষ্টা করুন।')),
        );
      }
    }
  }

  Future<void> _askWithImage(String message) async {
    final image = _selectedImage;
    if (image == null || _thinking) return;
    setState(() {
      _thinking = true;
      _answer = 'ছবি বিশ্লেষণ করা হচ্ছে...';
    });
    try {
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);
      final extension = image.name.toLowerCase().split('.').last;
      final mime = extension == 'png' ? 'image/png' : 'image/jpeg';
      final response = await http.post(
        Uri.parse('https://meyas-ai-voice.onrender.com/vision'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message': message.isEmpty ? 'এই ছবিটি বিশ্লেষণ করুন।' : message,
          'image': 'data:$mime;base64,$base64Image',
        }),
      ).timeout(const Duration(seconds: 90));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(data['error'] ?? 'Image analysis failed');
      }
      final answer = (data['answer'] ?? '').toString();
      if (answer.isEmpty) throw Exception('No answer');
      _conversationHistory.add({'role': 'user', 'content': '[ছবি] $message'});
      _conversationHistory.add({'role': 'assistant', 'content': answer});
      if (_conversationHistory.length > 12) {
        _conversationHistory = _conversationHistory.sublist(_conversationHistory.length - 12);
      }
      await _saveMemory();
      if (!mounted) return;
      setState(() {
        _answer = answer;
        _selectedImage = null;
        _mode = 'general';
      });
      await _tts.setLanguage(_language == 'bn_BD' ? 'bn-BD' : 'en-US');
      await _tts.speak(answer);
    } catch (_) {
      if (mounted) setState(() => _answer = 'ছবি বিশ্লেষণ করা যায়নি। ইন্টারনেট, সার্ভার ও ছবির সাইজ পরীক্ষা করুন।');
    } finally {
      if (mounted) setState(() => _thinking = false);
    }
  }

  Future<void> _askMeya(String message) async {
    if (!mounted) return;
    if (_selectedImage != null) {
      await _askWithImage(message);
      return;
    }
    if (await _handleOfflineCommand(message)) return;
    setState(() {
      _thinking = true;
      _answer = 'MEYA ভাবছে...';
    });

    try {
      final response = await http
          .post(
            Uri.parse(_apiUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'message': message,
              'history': _conversationHistory,
              'mode': _mode,
            }),
          )
          .timeout(const Duration(seconds: 60));

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(data['error'] ?? 'Server error');
      }

      final answer = (data['answer'] ?? '').toString();
      if (answer.isEmpty) throw Exception('উত্তর পাওয়া যায়নি');

      if (!mounted) return;
      _conversationHistory.add({'role': 'user', 'content': message});
      _conversationHistory.add({'role': 'assistant', 'content': answer});
      if (_conversationHistory.length > 12) {
        _conversationHistory = _conversationHistory.sublist(_conversationHistory.length - 12);
      }
      await _saveMemory();
      if (!mounted) return;
      setState(() => _answer = answer);
      await _tts.setLanguage(_language == 'bn_BD' ? 'bn-BD' : 'en-US');
      await _tts.speak(answer);
    } catch (e) {
      if (!mounted) return;
      setState(() => _answer =
          'দুঃখিত, AI-এর সঙ্গে সংযোগ করা যায়নি। ইন্টারনেট বা সার্ভার পরীক্ষা করুন।');
    } finally {
      if (mounted) setState(() => _thinking = false);
    }
  }

  Future<void> _sendTypedMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _thinking) return;
    _messageController.clear();
    FocusScope.of(context).unfocus();
    await _askMeya(message);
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
          IconButton(
            tooltip: 'নোট',
            onPressed: _thinking ? null : _openNotes,
            icon: const Icon(Icons.note_alt_outlined),
          ),
          IconButton(
            tooltip: 'স্মৃতি মুছুন',
            onPressed: _thinking ? null : _clearMemory,
            icon: const Icon(Icons.delete_outline),
          ),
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Your Personal Voice Assistant',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),

              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                value: _mode,
                decoration: const InputDecoration(
                  labelText: 'MEYA শেখার মোড',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'general', child: Text('সাধারণ AI Assistant')),
                  DropdownMenuItem(value: 'math', child: Text('গণিত শিক্ষক')),
                  DropdownMenuItem(value: 'study', child: Text('পড়াশোনার শিক্ষক')),
                  DropdownMenuItem(value: 'image', child: Text('ছবি বিশ্লেষণ ও সম্পাদনার পরামর্শ')),
                ],
                onChanged: _thinking ? null : (value) {
                  if (value != null) setState(() => _mode = value);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _thinking ? null : _pickImage,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('ছবি নির্বাচন'),
                    ),
                  ),
                  if (_selectedImage != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'ছবি বাদ দিন',
                      onPressed: () => setState(() => _selectedImage = null),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ],
              ),
              if (_selectedImage != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(_selectedImage!.path),
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.contain,
                  ),
                ),
              ],
              const SizedBox(height: 22),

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
                _thinking
                    ? 'MEYA is thinking...'
                    : (_listening ? 'Listening...' : 'Say something to MEYA'),
                style: const TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 24),
              _messageBox(_recognizedText),
              if (_answer.isNotEmpty) ...[
                const SizedBox(height: 14),
                _messageBox(_answer),
              ],
              const SizedBox(height: 18),
              TextField(
                controller: _messageController,
                enabled: !_thinking,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendTypedMessage(),
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'এখানে লিখে MEYA-কে প্রশ্ন করুন',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: 'পাঠান',
                    onPressed: _thinking ? null : _sendTypedMessage,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _thinking
                          ? null
                          : (_listening ? _stopListening : _startListening),
                      icon: Icon(_listening ? Icons.stop : Icons.mic),
                      label: Text(_listening ? 'Stop' : 'Speak'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _thinking ? null : _speakSample,
                      icon: const Icon(Icons.volume_up),
                      label: const Text('Test voice'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _thinking ? null : _toggleWakeWord,
                  icon: Icon(_wakeMode ? Icons.hearing_disabled : Icons.hearing),
                  label: Text(_wakeMode ? 'Hey MEYA বন্ধ করুন' : 'Hey MEYA চালু করুন'),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _wakeMode
                    ? 'অ্যাপ খোলা রেখে “Hey MEYA” বলুন।'
                    : 'Wake word চালু করতে বোতাম চাপুন।',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF10243A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, height: 1.5),
      ),
    );
  }
}
