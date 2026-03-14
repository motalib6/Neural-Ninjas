import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../providers/scan_provider.dart';
import '../widgets/voice_assistant.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  const ChatMessage({required this.text, required this.isUser});
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final List<ChatMessage> _messages = [
    const ChatMessage(
        text: 'Namaste! Main AgriScan AI hun. '
            'Apni fasal ke baare mein poochhein 🌾',
        isUser: false),
  ];
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  bool _loading = false;
  String _sessionId = '';
  String _selectedLanguage = 'hi';

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    setState(() {
      _messages.add(ChatMessage(text: text, isUser: true));
      _loading = true;
      _controller.clear();
    });
    _scrollToBottom();

    try {
      if (_sessionId.isEmpty) {
        final init = await ApiService.initChat(
          farmerName: 'Farmer',
          crop: 'Wheat',
          healthScore: 50,
          disease: 'Unknown',
          language: _selectedLanguage,
        );
        _sessionId = (init['session_id'] ?? '').toString();
      }

      final reply = await ApiService.sendChatMessage(
        sessionId: _sessionId,
        message: text,
      );
      setState(() {
        _messages.add(ChatMessage(text: reply, isUser: false));
        _loading = false;
      });
    } catch (_) {
      setState(() {
        _messages.add(const ChatMessage(
            text: 'Network error. Backend check karein.', isUser: false));
        _loading = false;
      });
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext ctx) {
    final provider = Provider.of<ScanProvider>(ctx);
    _selectedLanguage = provider.selectedLanguage;
    final botText = _messages.where((m) => !m.isUser).isNotEmpty
        ? _messages.lastWhere((m) => !m.isUser).text
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Chat 💬'),
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
      ),
      body: Column(children: [
        // Messages
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            itemCount: _messages.length + (_loading ? 1 : 0),
            itemBuilder: (_, i) {
              if (i == _messages.length) {
                // Typing indicator
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(18)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Color(0xFF1B5E20))),
                      SizedBox(width: 8),
                      Text('Typing...'),
                    ]),
                  ),
                );
              }

              final msg = _messages[i];
              return Align(
                alignment:
                    msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(ctx).size.width * 0.75),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color:
                        msg.isUser ? const Color(0xFF1B5E20) : Colors.grey[200],
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(msg.isUser ? 18 : 4),
                      bottomRight: Radius.circular(msg.isUser ? 4 : 18),
                    ),
                  ),
                  child: Text(
                    msg.text,
                    style: TextStyle(
                        color: msg.isUser ? Colors.white : Colors.black87,
                        fontSize: 14),
                  ),
                ),
              );
            },
          ),
        ),

        // Input bar
        Container(
          decoration: BoxDecoration(color: Colors.white, boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 8,
                offset: const Offset(0, -2))
          ]),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      onSubmitted: _send,
                      decoration: InputDecoration(
                        hintText: 'Kuch bhi poochhein...',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: const BorderSide(color: Color(0xFF1B5E20))),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FloatingActionButton.small(
                    backgroundColor: const Color(0xFF1B5E20),
                    onPressed: () => _send(_controller.text),
                    child: const Icon(Icons.send, color: Colors.white, size: 18),
                  ),
                ]),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: VoiceAssistantBar(
                    language: _selectedLanguage,
                    onTranscript: (text) {
                      _controller.text = text;
                      _send(text);
                    },
                    textToSpeak: botText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}
