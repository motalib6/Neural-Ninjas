import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';

import '../services/api_service.dart';

/// Mic (hold to record) + speaker (TTS) widget.
class VoiceAssistantBar extends StatefulWidget {
  final String language;
  final Function(String) onTranscript;
  final String? textToSpeak;

  const VoiceAssistantBar({
    super.key,
    required this.language,
    required this.onTranscript,
    this.textToSpeak,
  });

  @override
  State<VoiceAssistantBar> createState() => _VoiceAssistantBarState();
}

class _VoiceAssistantBarState extends State<VoiceAssistantBar>
    with SingleTickerProviderStateMixin {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  StreamSubscription<List<int>>? _recordSub;
  final List<int> _recordedBytes = [];

  bool _isRecording = false;
  bool _isSpeaking = false;
  bool _busy = false;

  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.12).animate(_pulseCtrl);
  }

  @override
  void dispose() {
    _recordSub?.cancel();
    _recorder.dispose();
    _player.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    if (_busy || _isRecording) return;
    final permission = await _recorder.hasPermission();
    if (!permission) return;

    _recordedBytes.clear();

    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.opus,
        sampleRate: 48000,
        bitRate: 128000,
      ),
    );

    _recordSub = stream.listen((chunk) {
      _recordedBytes.addAll(chunk);
    });

    if (mounted) {
      setState(() => _isRecording = true);
    }
  }

  Future<void> _stopAndTranscribe() async {
    if (!_isRecording) return;

    setState(() {
      _isRecording = false;
      _busy = true;
    });

    try {
      await _recorder.stop();
      await _recordSub?.cancel();
      _recordSub = null;

      if (_recordedBytes.isEmpty) {
        if (mounted) setState(() => _busy = false);
        return;
      }

      final data = await ApiService.speechToText(
        audioBytes: _recordedBytes,
        fileName: 'voice_input.webm',
        language: widget.language,
      );

      final transcript = (data['text'] ?? '').toString().trim();
      if (transcript.isNotEmpty) {
        widget.onTranscript(transcript);
      }
    } catch (_) {
      // demo-safe silent fallback
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> speakText(String text) async {
    if (_busy || _isSpeaking || text.trim().isEmpty) return;

    setState(() {
      _busy = true;
      _isSpeaking = true;
    });

    try {
      final resp = await ApiService.textToSpeech(
        text: text,
        language: widget.language,
      );
      final audioB64 = (resp['audio_base64'] ?? '').toString();
      if (audioB64.isNotEmpty) {
        final bytes = base64Decode(audioB64);
        await _player.play(BytesSource(bytes));
        await _player.onPlayerComplete.first;
      }
    } catch (_) {
      // demo-safe silent fallback
    } finally {
      if (mounted) {
        setState(() {
          _isSpeaking = false;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTapDown: (_) => _startRecording(),
            onTapUp: (_) => _stopAndTranscribe(),
            onTapCancel: _stopAndTranscribe,
            child: AnimatedBuilder(
              animation: _pulseAnim,
              builder: (context, _) {
                return Transform.scale(
                  scale: _isRecording ? _pulseAnim.value : 1.0,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isRecording ? Colors.red : const Color(0xFF2E7D32),
                      boxShadow: _isRecording
                          ? [
                              BoxShadow(
                                color: Colors.red.withOpacity(0.35),
                                blurRadius: 14,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(
                      _isRecording ? Icons.stop : Icons.mic,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: widget.textToSpeak != null
                ? () => speakText(widget.textToSpeak!)
                : null,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _isSpeaking ? Colors.orange : Colors.blue.shade700,
              ),
              child: Icon(
                _isSpeaking ? Icons.volume_up : Icons.volume_up_outlined,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF1B5E20).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _langLabel(widget.language),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1B5E20),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _langLabel(String code) {
    const labels = {
      'hi': '🇮🇳 हिंदी',
      'mr': 'मराठी',
      'gu': 'ગુજરાતી',
      'pa': 'ਪੰਜਾਬੀ',
      'bn': 'বাংলা',
      'te': 'తెలుగు',
      'ta': 'தமிழ்',
      'kn': 'ಕನ್ನಡ',
      'ml': 'മലയാളം',
      'or': 'ଓଡ଼ିଆ',
      'en': '🌐 English',
    };
    return labels[code] ?? code.toUpperCase();
  }
}

class LanguageSelector extends StatelessWidget {
  final String selected;
  final Function(String) onChanged;

  static const languages = {
    'hi': '🇮🇳 हिंदी',
    'mr': 'मराठी',
    'gu': 'ગુજરાતી',
    'pa': 'ਪੰਜਾਬੀ',
    'bn': 'বাংলা',
    'te': 'తెలుగు',
    'ta': 'தமிழ்',
    'kn': 'ಕನ್ನಡ',
    'ml': 'മലയാളം',
    'or': 'ଓଡ଼ିଆ',
    'en': '🌐 English',
  };

  const LanguageSelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: languages.entries.map((e) {
        final isSelected = selected == e.key;
        return GestureDetector(
          onTap: () => onChanged(e.key),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF2E7D32) : Colors.grey[200],
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? const Color(0xFF2E7D32) : Colors.grey,
              ),
            ),
            child: Text(
              e.value,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.black87,
                fontSize: 13,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
