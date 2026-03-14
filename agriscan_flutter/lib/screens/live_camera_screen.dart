import 'dart:async';
import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../providers/scan_provider.dart';
import '../utils/constants.dart';
import 'result_screen.dart';

class LiveCameraScreen extends StatefulWidget {
  const LiveCameraScreen({super.key});

  @override
  State<LiveCameraScreen> createState() => _LiveCameraScreenState();
}

class _LiveCameraScreenState extends State<LiveCameraScreen>
    with WidgetsBindingObserver {
  CameraController? _camCtrl;
  List<CameraDescription> _cameras = [];
  bool _cameraReady = false;
  int _camIdx = 0;

  Timer? _detectTimer;
  bool _detecting = false;
  String _disease = '';
  double _confidence = 0;
  String _severity = '';
  String _cropName = '';
  bool _hasResult = false;

  String _selectedLang = 'hi';
  String _displayText = '';

  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();
  bool _isSpeaking = false;
  bool _isListening = false;
  String _userQuestion = '';
  String _aiAnswer = '';
  bool _answerLoading = false;

  bool _showChat = false;
  bool _flashOn = false;
  bool _scanPaused = false;

  DateTime _lastSpoke = DateTime.now().subtract(const Duration(seconds: 10));

  final Map<String, String> _languages = {
    'hi': '🇮🇳 Hindi',
    'en': '🌐 English',
    'pa': '🌾 Punjabi',
    'mr': '🏙️ Marathi',
    'gu': '🌺 Gujarati',
    'bn': '🐟 Bengali',
    'te': '🌴 Telugu',
    'ta': '🎭 Tamil',
    'kn': '🏔️ Kannada',
    'ml': '🌊 Malayalam',
    'or': '🏛️ Odia',
    'as': '🌿 Assamese',
    'ur': '🌙 Urdu',
  };

  final Map<String, Map<String, String>> _translations = {
    'Early Blight': {
      'hi': 'अगेती झुलसा बीमारी मिली — Mancozeb spray करें',
      'en': 'Early Blight detected — Apply Mancozeb spray',
      'pa': 'ਅਗੇਤੀ ਝੁਲਸ ਬਿਮਾਰੀ — Mancozeb ਸਪਰੇ ਕਰੋ',
      'mr': 'अर्ली ब्लाइट आढळली — Mancozeb फवारणी करा',
      'te': 'ముందస్తు తెగులు కనిపించింది — Mancozeb పిచికారి చేయండి',
      'ta': 'முன் கருகல் நோய் — Mancozeb தெளிப்பு செய்யுங்கள்',
      'bn': 'আর্লি ব্লাইট পাওয়া গেছে — Mancozeb স্প্রে করুন',
      'gu': 'અગ્રિ ઝળ રોગ — Mancozeb છંટકાવ કરો',
      'kn': 'ಮುಂಚಿನ ಬ್ಲೈಟ್ ಕಂಡುಬಂತು — Mancozeb ಸಿಂಪಡಿಸಿ',
      'or': 'ଅର୍ଲି ବ୍ଲାଇଟ — Mancozeb ସ୍ପ୍ରେ କରନ୍ତୁ',
    },
    'Leaf Rust': {
      'hi': 'पत्ती जंग रोग मिला — Propiconazole spray करें',
      'en': 'Leaf Rust detected — Apply Propiconazole',
      'pa': 'ਪੱਤਾ ਜੰਗਾਲ — Propiconazole ਸਪਰੇ ਕਰੋ',
      'mr': 'पान गंज रोग — Propiconazole फवारणी',
      'te': 'ఆకు తుప్పు — Propiconazole పిచికారి',
      'ta': 'இலை துரு — Propiconazole தெளிப்பு',
      'bn': 'পাতার মরিচা — Propiconazole স্প্রে',
      'or': 'ପତ୍ର ମୋର — Propiconazole ସ୍ପ୍ରେ',
    },
    'Healthy': {
      'hi': '✅ फसल बिल्कुल स्वस्थ है! कोई बीमारी नहीं',
      'en': '✅ Crop is completely healthy! No disease found',
      'pa': '✅ ਫਸਲ ਬਿਲਕੁਲ ਸਿਹਤਮੰਦ ਹੈ! ਕੋਈ ਬਿਮਾਰੀ ਨਹੀਂ',
      'mr': '✅ पीक पूर्णपणे निरोगी आहे!',
      'te': '✅ పంట పూర్తిగా ఆరోగ్యంగా ఉంది!',
      'ta': '✅ பயிர் முற்றிலும் ஆரோக்யமாக உள்ளது!',
      'bn': '✅ ফসল সম্পূর্ণ সুস্থ! কোনো রোগ নেই',
      'or': '✅ ଫସଲ ସମ୍ପୂର୍ଣ ସୁସ୍ଥ! କୋଣସି ରୋଗ ନାହିଁ',
    },
    'Powdery Mildew': {
      'hi': 'चूर्णिल फफूंदी मिली — Sulfur spray करें',
      'en': 'Powdery Mildew detected — Apply Sulfur spray',
      'pa': 'ਚੂਰਨੀ ਉੱਲੀ — Sulfur ਸਪਰੇ ਕਰੋ',
      'mr': 'भुरी बुरशी — Sulfur फवारणी करा',
      'or': 'ପାଉଡ଼ି ମଇଳ — Sulfur ସ୍ପ୍ରେ କରନ୍ତୁ',
    },
    'Nutrient Deficiency - Nitrogen': {
      'hi': 'नाइट्रोजन की कमी — Urea 5kg/बीघा दें',
      'en': 'Nitrogen Deficiency — Apply Urea 5kg/bigha',
      'pa': 'ਨਾਈਟ੍ਰੋਜਨ ਦੀ ਕਮੀ — Urea 5kg/ਵਿੱਘਾ ਦਿਓ',
      'or': 'ନାଇଟ୍ରୋଜେନ ଅଭାବ — Urea ଦିଅନ୍ତୁ',
    },
  };

  String get _baseUrl => kIsWeb ? 'http://localhost:5000' : AppConstants.backendUrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
    _initTTS();
    _initSTT();
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) return;
      await _startCamera(_camIdx);
    } catch (e) {
      debugPrint('Camera init error: $e');
    }
  }

  Future<void> _startCamera(int idx) async {
    if (_cameras.isEmpty) return;

    await _camCtrl?.dispose();
    _camCtrl = CameraController(
      _cameras[idx],
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    try {
      await _camCtrl!.initialize();
      if (!mounted) return;
      setState(() => _cameraReady = true);
      _startLiveDetection();
    } catch (e) {
      debugPrint('Camera start error: $e');
    }
  }

  Future<void> _initTTS() async {
    await _tts.setLanguage('hi-IN');
    await _tts.setSpeechRate(0.85);
    await _tts.setVolume(1.0);
    _tts.setCompletionHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
  }

  Future<void> _initSTT() async {
    await _stt.initialize();
  }

  void _startLiveDetection() {
    _detectTimer?.cancel();
    _detectTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _detectFrame(),
    );
  }

  Future<void> _detectFrame() async {
    if (_detecting || !_cameraReady || _scanPaused || _camCtrl == null) return;
    if (!_camCtrl!.value.isInitialized) return;

    _detecting = true;

    try {
      final xFile = await _camCtrl!.takePicture();
      final bytes = await xFile.readAsBytes();
      final b64 = base64Encode(bytes);

      final res = await http
          .post(
            Uri.parse('$_baseUrl/scan'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'image': b64,
              'crop_type': 'auto',
              'latitude': 20.2961,
              'longitude': 85.8245,
              'state': 'Odisha',
              'source': 'live_camera',
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data['success'] == true && mounted) {
          final newDisease = (data['disease'] ?? '').toString();
          final newConfidence = (data['confidence'] ?? 0).toDouble();
          final newCrop = (data['detected_crop'] ?? 'Crop').toString();
          final newSeverity = (data['severity'] ?? 'medium').toString();

          setState(() {
            _disease = newDisease;
            _confidence = newConfidence;
            _cropName = newCrop;
            _severity = newSeverity;
            _hasResult = true;
            _displayText = _getTranslation(newDisease);
          });

          await _autoSpeak(newDisease, newConfidence);
        }
      }
    } catch (e) {
      debugPrint('Live detect error: $e');
    } finally {
      _detecting = false;
    }
  }

  String _getTranslation(String disease) {
    final langMap = _translations[disease];
    if (langMap != null) {
      return langMap[_selectedLang] ?? langMap['hi'] ?? disease;
    }
    return disease;
  }

  Future<void> _autoSpeak(String disease, double conf) async {
    if (DateTime.now().difference(_lastSpoke).inSeconds < 10) return;
    if (conf < 60) return;

    _lastSpoke = DateTime.now();
    final text = _getTranslation(disease);
    if (text.isEmpty) return;

    await _tts.setLanguage(_getTTSLang(_selectedLang));
    if (mounted) setState(() => _isSpeaking = true);
    await _tts.speak(text);
  }

  String _getTTSLang(String code) {
    const map = {
      'hi': 'hi-IN',
      'en': 'en-IN',
      'pa': 'pa-IN',
      'mr': 'mr-IN',
      'gu': 'gu-IN',
      'bn': 'bn-IN',
      'te': 'te-IN',
      'ta': 'ta-IN',
      'kn': 'kn-IN',
      'ml': 'ml-IN',
      'or': 'or-IN',
    };
    return map[code] ?? 'hi-IN';
  }

  Future<void> _captureAndAnalyze() async {
    if (!_cameraReady || _camCtrl == null) return;
    setState(() => _scanPaused = true);

    try {
      final xFile = await _camCtrl!.takePicture();
      final bytes = await xFile.readAsBytes();
      final scanProvider = context.read<ScanProvider>();

      await scanProvider.scanImage(
        imageBytes: bytes,
        cropType: 'auto',
        lat: 20.2961,
        lng: 85.8245,
        state: 'Odisha',
        source: 'live_camera_capture',
      );

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ResultScreen()),
        );
      }
    } catch (e) {
      debugPrint('Capture error: $e');
    } finally {
      if (mounted) setState(() => _scanPaused = false);
    }
  }

  Future<void> _startListening() async {
    if (!await _stt.initialize()) return;
    setState(() => _isListening = true);

    _stt.listen(
      localeId: _selectedLang == 'en' ? 'en_IN' : 'hi_IN',
      onResult: (result) {
        setState(() => _userQuestion = result.recognizedWords);
        if (result.finalResult) {
          _stopListening();
          _askAI(_userQuestion);
        }
      },
    );
  }

  void _stopListening() {
    _stt.stop();
    setState(() => _isListening = false);
  }

  Future<void> _askAI(String question) async {
    if (question.isEmpty) return;
    setState(() => _answerLoading = true);

    try {
      final res = await http
          .post(
            Uri.parse('$_baseUrl/chat'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'message': question,
              'language': _selectedLang,
              'context': 'Disease: $_disease, Crop: $_cropName',
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final answer = (data['response'] ?? data['answer'] ?? '').toString();
        setState(() {
          _aiAnswer = answer;
          _answerLoading = false;
        });

        await _tts.setLanguage(_getTTSLang(_selectedLang));
        setState(() => _isSpeaking = true);
        await _tts.speak(answer);
      } else {
        setState(() {
          _aiAnswer = 'Server response issue. Thodi der baad try karo.';
          _answerLoading = false;
        });
      }
    } catch (_) {
      setState(() {
        _aiAnswer = 'Jawab load nahi ho paya. Internet check karo.';
        _answerLoading = false;
      });
    }
  }

  Future<void> _toggleFlash() async {
    if (_camCtrl == null) return;
    _flashOn = !_flashOn;
    await _camCtrl!.setFlashMode(_flashOn ? FlashMode.torch : FlashMode.off);
    setState(() {});
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    _detectTimer?.cancel();
    _camIdx = (_camIdx + 1) % _cameras.length;
    await _startCamera(_camIdx);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detectTimer?.cancel();
    _camCtrl?.dispose();
    _tts.stop();
    _stt.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_camCtrl == null) return;
    if (state == AppLifecycleState.inactive) {
      _detectTimer?.cancel();
      _camCtrl?.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _startCamera(_camIdx);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (_cameraReady && _camCtrl != null)
            Positioned.fill(child: CameraPreview(_camCtrl!))
          else
            const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: 16),
                  Text('Camera shuru ho raha hai...',
                      style: TextStyle(color: Colors.white)),
                ],
              ),
            ),

          if (_cameraReady)
            Positioned.fill(
              child: CustomPaint(
                painter: ScanOverlayPainter(
                  hasResult: _hasResult,
                  severity: _severity,
                  isScanning: _detecting,
                ),
              ),
            ),

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 8,
                left: 16,
                right: 16,
                bottom: 12,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.8),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Colors.black45,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    '🌾 Live Scan',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  _TopBtn(
                    icon: _flashOn ? Icons.flash_on : Icons.flash_off,
                    onTap: _toggleFlash,
                  ),
                  const SizedBox(width: 8),
                  if (_cameras.length > 1)
                    _TopBtn(
                      icon: Icons.cameraswitch,
                      onTap: _switchCamera,
                    ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _showLangPicker,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white30),
                      ),
                      child: Text(
                        _languages[_selectedLang]!.split(' ').first,
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_detecting)
            Positioned(
              top: MediaQuery.of(context).padding.top + 70,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF4CAF50),
                        ),
                      ),
                      SizedBox(width: 8),
                      Text('AI scan kar raha hai...',
                          style: TextStyle(color: Colors.white, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),

          if (_hasResult)
            Positioned(
              left: 0,
              right: 0,
              bottom: 100,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _severity == 'critical'
                        ? Colors.red
                        : _severity == 'healthy'
                            ? Colors.green
                            : Colors.orange,
                    width: 2,
                  ),
                ),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _disease,
                                style: TextStyle(
                                  color: _severity == 'healthy'
                                      ? Colors.greenAccent
                                      : _severity == 'critical'
                                          ? Colors.redAccent
                                          : Colors.orangeAccent,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '$_cropName • ${_confidence.toStringAsFixed(1)}% confidence',
                                style: const TextStyle(color: Colors.white60, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _severity == 'critical'
                                ? Colors.red[900]
                                : _severity == 'healthy'
                                    ? Colors.green[900]
                                    : Colors.orange[900],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _severity.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _displayText,
                        style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _ActionBtn(
                          icon: _isSpeaking ? Icons.stop : Icons.volume_up,
                          label: _isSpeaking ? 'Roko' : 'Suno',
                          color: Colors.blue,
                          onTap: () async {
                            if (_isSpeaking) {
                              await _tts.stop();
                              if (mounted) setState(() => _isSpeaking = false);
                            } else {
                              await _autoSpeak(_disease, 100);
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        _ActionBtn(
                          icon: _isListening ? Icons.mic : Icons.mic_none,
                          label: _isListening ? 'Sun raha...' : 'Poochho',
                          color: _isListening ? Colors.red : Colors.purple,
                          onTap: () {
                            setState(() => _showChat = true);
                            if (_isListening) {
                              _stopListening();
                            } else {
                              _startListening();
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        _ActionBtn(
                          icon: Icons.open_in_full,
                          label: 'Details',
                          color: const Color(0xFF1B5E20),
                          onTap: _captureAndAnalyze,
                        ),
                      ],
                    ),
                    if (_showChat) ...[
                      const SizedBox(height: 10),
                      if (_userQuestion.isNotEmpty)
                        _ChatBubble(text: _userQuestion, isUser: true),
                      if (_answerLoading)
                        const Padding(
                          padding: EdgeInsets.all(8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              ),
                              SizedBox(width: 8),
                              Text('AI soch raha hai...', style: TextStyle(color: Colors.white60)),
                            ],
                          ),
                        )
                      else if (_aiAnswer.isNotEmpty)
                        _ChatBubble(text: _aiAnswer, isUser: false),
                    ],
                  ],
                ),
              ),
            ),

          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                bottom: MediaQuery.of(context).padding.bottom + 16,
                top: 16,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.9),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _BottomBtn(
                    icon: _scanPaused ? Icons.play_arrow : Icons.pause,
                    label: _scanPaused ? 'Resume' : 'Pause',
                    onTap: () => setState(() => _scanPaused = !_scanPaused),
                  ),
                  GestureDetector(
                    onTap: _captureAndAnalyze,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        color: const Color(0xFF1B5E20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.green.withValues(alpha: 0.5),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.camera_alt, color: Colors.white, size: 32),
                    ),
                  ),
                  _BottomBtn(
                    icon: Icons.photo_library,
                    label: 'Gallery',
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showLangPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'भाषा चुनें / Language Select:',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _languages.entries.map((e) {
                final selected = _selectedLang == e.key;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedLang = e.key;
                      _displayText = _getTranslation(_disease);
                    });
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xFF1B5E20) : Colors.grey[800],
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? Colors.green : Colors.grey[700]!,
                      ),
                    ),
                    child: Text(
                      e.value,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class ScanOverlayPainter extends CustomPainter {
  final bool hasResult;
  final String severity;
  final bool isScanning;

  ScanOverlayPainter({
    required this.hasResult,
    required this.severity,
    required this.isScanning,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final color = hasResult
        ? (severity == 'healthy'
            ? const Color(0xFF4CAF50)
            : severity == 'critical'
                ? const Color(0xFFF44336)
                : const Color(0xFFFF9800))
        : const Color(0xFF4CAF50);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final bw = size.width * 0.75;
    final bh = size.height * 0.45;
    final l = cx - bw / 2;
    final t = cy - bh / 2;
    final r = cx + bw / 2;
    final b = cy + bh / 2;
    const cn = 30.0;

    final bgPaint = Paint()..color = Colors.black.withValues(alpha: 0.4);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, t), bgPaint);
    canvas.drawRect(Rect.fromLTWH(0, b, size.width, size.height - b), bgPaint);
    canvas.drawRect(Rect.fromLTWH(0, t, l, bh), bgPaint);
    canvas.drawRect(Rect.fromLTWH(r, t, size.width - r, bh), bgPaint);

    canvas.drawLine(Offset(l, t + cn), Offset(l, t), paint);
    canvas.drawLine(Offset(l, t), Offset(l + cn, t), paint);

    canvas.drawLine(Offset(r - cn, t), Offset(r, t), paint);
    canvas.drawLine(Offset(r, t), Offset(r, t + cn), paint);

    canvas.drawLine(Offset(l, b - cn), Offset(l, b), paint);
    canvas.drawLine(Offset(l, b), Offset(l + cn, b), paint);

    canvas.drawLine(Offset(r - cn, b), Offset(r, b), paint);
    canvas.drawLine(Offset(r, b), Offset(r, b - cn), paint);

    if (isScanning) {
      final scanPaint = Paint()
        ..color = color.withValues(alpha: 0.6)
        ..strokeWidth = 1.5;
      final scanY = t + (b - t) * 0.5;
      canvas.drawLine(Offset(l + 10, scanY), Offset(r - 10, scanY), scanPaint);
    }
  }

  @override
  bool shouldRepaint(ScanOverlayPainter old) =>
      old.hasResult != hasResult ||
      old.severity != severity ||
      old.isScanning != isScanning;
}

class _TopBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _TopBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(
          color: Colors.black45,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(color: Colors.white, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _BottomBtn({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(color: Colors.white24, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final String text;
  final bool isUser;
  const _ChatBubble({required this.text, required this.isUser});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(maxWidth: 280),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF1B5E20) : Colors.grey[800],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
        ),
      ),
    );
  }
}