import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../providers/scan_provider.dart';
import '../utils/constants.dart';
import 'result_screen.dart';

class AgriScanLensScreen extends StatefulWidget {
  const AgriScanLensScreen({super.key});

  @override
  State<AgriScanLensScreen> createState() => _AgriScanLensScreenState();
}

class _AgriScanLensScreenState extends State<AgriScanLensScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  String get _baseUrl =>
      kIsWeb ? 'http://localhost:5000' : AppConstants.backendUrl;

  CameraController? _cam;
  List<CameraDescription> _cameras = [];
  bool _camReady = false;
  int _camIdx = 0;
  bool _flashOn = false;

  int _tab = 0;
  late TabController _tabCtrl;

  Timer? _liveTimer;
  bool _detecting = false;
  bool _livePaused = false;
  String _liveDisease = '';
  double _liveConf = 0.0;
  String _liveSeverity = '';
  String _liveCrop = '';
  bool _liveHasResult = false;
  String _liveText = '';

  String _lang = 'hi';
  final Map<String, String> _langs = {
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

  final Map<String, Map<String, String>> _t = {
    'Early Blight': {
      'hi': '🔴 अगेती झुलसा — Mancozeb 2g/L spray करें',
      'en': '🔴 Early Blight — Apply Mancozeb 2g/L',
      'or': '🔴 ଅଗ୍ରଣୀ ଝୁଲସା — Mancozeb ସ୍ପ୍ରେ କରନ୍ତୁ',
      'pa': '🔴 ਅਗੇਤੀ ਝੁਲਸ — Mancozeb ਸਪਰੇ',
      'mr': '🔴 अर्ली ब्लाइट — Mancozeb फवारणी',
      'bn': '🔴 আর্লি ব্লাইট — Mancozeb স্প্রে',
      'te': '🔴 ముందస్తు తెగులు — Mancozeb పిచికారి',
      'ta': '🔴 முன் கருகல் — Mancozeb தெளிப்பு',
      'gu': '🔴 અગ્રિ ઝળ — Mancozeb છંટકાવ',
      'kn': '🔴 ಮುಂಚಿನ ಬ್ಲೈಟ್ — Mancozeb ಸಿಂಪಡಿಸಿ',
    },
    'Leaf Rust': {
      'hi': '🟠 पत्ती जंग — Propiconazole 1ml/L spray',
      'en': '🟠 Leaf Rust — Apply Propiconazole 1ml/L',
      'or': '🟠 ପତ୍ର ମୋର — Propiconazole ସ୍ପ୍ରେ',
      'pa': '🟠 ਪੱਤਾ ਜੰਗਾਲ — Propiconazole spray',
      'bn': '🟠 পাতার মরিচা — Propiconazole স্প্রে',
      'te': '🟠 ఆకు తుప్పు — Propiconazole పిచికారి',
      'ta': '🟠 இலை துரு — Propiconazole தெளிப்பு',
    },
    'Powdery Mildew': {
      'hi': '🟡 चूर्णिल फफूंदी — Sulfur 3g/L spray',
      'en': '🟡 Powdery Mildew — Sulfur 3g/L spray',
      'or': '🟡 ପାଉଡ଼ି ମଇଳ — Sulfur ସ୍ପ୍ରେ',
      'pa': '🟡 ਚੂਰਨੀ ਉੱਲੀ — Sulfur spray',
    },
    'Healthy': {
      'hi': '✅ फसल बिल्कुल स्वस्थ! कोई बीमारी नहीं',
      'en': '✅ Crop completely healthy! No disease',
      'or': '✅ ଫସଲ ସୁସ୍ଥ! କୋଣସି ରୋଗ ନାହିଁ',
      'pa': '✅ ਫਸਲ ਸਿਹਤਮੰਦ! ਕੋਈ ਬਿਮਾਰੀ ਨਹੀਂ',
      'mr': '✅ पीक निरोगी! कोणताही रोग नाही',
      'bn': '✅ ফসল সুস্থ! কোনো রোগ নেই',
      'te': '✅ పంట ఆరోగ్యంగా ఉంది!',
      'ta': '✅ பயிர் ஆரோக்யமாக உள்ளது!',
    },
    'Nutrient Deficiency - Nitrogen': {
      'hi': '🟡 नाइट्रोजन कमी — Urea 5kg/बीघा दें',
      'en': '🟡 Nitrogen low — Apply Urea 5kg/bigha',
      'or': '🟡 ନାଇଟ୍ରୋଜେନ ଅଭାବ — Urea ଦିଅନ୍ତୁ',
    },
    'Rice Blast': {
      'hi': '🔴 धान का ब्लास्ट — Tricyclazole 1g/L spray',
      'en': '🔴 Rice Blast — Tricyclazole 1g/L spray',
      'or': '🔴 ଧାନ ବ୍ଲାଷ୍ଟ — Tricyclazole ସ୍ପ୍ରେ',
    },
  };

  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();
  bool _speaking = false;
  bool _listening = false;
  String _voiceQ = '';
  String _voiceA = '';
  bool _answerLoading = false;
  DateTime _lastSpoke = DateTime.now().subtract(const Duration(seconds: 15));

  bool _analyzing = false;

  late AnimationController _scanLineCtrl;
  late Animation<double> _scanLineAnim;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _tabCtrl = TabController(length: 4, vsync: this);
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging && mounted) {
        setState(() => _tab = _tabCtrl.index);
        if (_tab == 2) {
          _startLiveDetection();
        } else {
          _stopLiveDetection();
        }
      }
    });

    _scanLineCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _scanLineAnim = Tween<double>(begin: 0, end: 1).animate(_scanLineCtrl);

    _initCamera();
    _initTTS();
    _initSTT();
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) return;
      await _startCam(_camIdx);
    } catch (e) {
      debugPrint('Camera init: $e');
    }
  }

  Future<void> _startCam(int idx) async {
    await _cam?.dispose();
    final controller = CameraController(
      _cameras[idx],
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    _cam = controller;
    try {
      await controller.initialize();
      if (!mounted) return;
      setState(() => _camReady = true);
    } catch (e) {
      debugPrint('Camera start: $e');
      if (mounted) {
        setState(() => _camReady = false);
      }
    }
  }

  Future<void> _initTTS() async {
    await _tts.setLanguage('hi-IN');
    await _tts.setSpeechRate(0.85);
    _tts.setCompletionHandler(() {
      if (mounted) {
        setState(() => _speaking = false);
      }
    });
    _tts.setCancelHandler(() {
      if (mounted) {
        setState(() => _speaking = false);
      }
    });
  }

  Future<void> _initSTT() async {
    try {
      await _stt.initialize();
    } catch (e) {
      debugPrint('STT init: $e');
    }
  }

  void _startLiveDetection() {
    _liveTimer?.cancel();
    _liveTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _detectLiveFrame(),
    );
  }

  void _stopLiveDetection() {
    _liveTimer?.cancel();
    _liveTimer = null;
  }

  Future<void> _detectLiveFrame() async {
    if (_detecting || !_camReady || _livePaused || _cam == null || _analyzing) {
      return;
    }
    _detecting = true;
    try {
      final xf = await _cam!.takePicture();
      final bytes = await xf.readAsBytes();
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
              'source': 'live',
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (res.statusCode == 200 && mounted) {
        final d = jsonDecode(res.body) as Map<String, dynamic>;
        if (d['success'] == true) {
          final disease = (d['disease'] ?? '').toString();
          final conf = (d['confidence'] as num? ?? 0).toDouble();
          setState(() {
            _liveDisease = disease;
            _liveConf = conf;
            _liveSeverity = (d['severity'] ?? 'medium').toString();
            _liveCrop = (d['detected_crop'] ?? 'Crop').toString();
            _liveHasResult = true;
            _liveText = _getT(disease);
          });
          await _autoSpeak(disease, conf);
        }
      }
    } catch (e) {
      debugPrint('Live detect: $e');
    } finally {
      _detecting = false;
    }
  }

  String _getT(String disease) {
    final m = _t[disease];
    if (m == null) return disease;
    return m[_lang] ?? m['hi'] ?? disease;
  }

  Future<void> _autoSpeak(String disease, double conf) async {
    if (conf < 60) return;
    if (DateTime.now().difference(_lastSpoke).inSeconds < 12) return;
    _lastSpoke = DateTime.now();
    await _tts.setLanguage(_ttsLang(_lang));
    if (mounted) {
      setState(() => _speaking = true);
    }
    await _tts.speak(_getT(disease));
  }

  String _ttsLang(String c) {
    const m = {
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
    return m[c] ?? 'hi-IN';
  }

  Future<void> _scanBytes(Uint8List bytes, {required String source}) async {
    if (_analyzing) return;
    setState(() => _analyzing = true);
    try {
      await context.read<ScanProvider>().scanImage(
            imageBytes: bytes,
            cropType: 'auto',
            lat: 20.2961,
            lng: 85.8245,
            state: 'Odisha',
            source: source,
          );
      if (!mounted) return;
      final provider = context.read<ScanProvider>();
      if (provider.error.isNotEmpty) {
        _showSnack(provider.error);
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ResultScreen()),
      );
    } catch (e) {
      _showSnack('Error: $e');
    } finally {
      if (mounted) {
        setState(() => _analyzing = false);
      }
    }
  }

  Future<void> _captureAndScan() async {
    if (!_camReady || _cam == null || _analyzing) return;
    try {
      final xf = await _cam!.takePicture();
      final bytes = await xf.readAsBytes();
      await _scanBytes(bytes, source: 'lens_capture');
    } catch (e) {
      _showSnack('Capture error: $e');
    }
  }

  Future<void> _pickGallery() async {
    try {
      final xf = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (xf == null) return;
      final bytes = await xf.readAsBytes();
      await _scanBytes(bytes, source: 'gallery');
    } catch (e) {
      _showSnack('Gallery error: $e');
    }
  }

  Future<void> _startListen() async {
    final ok = await _stt.initialize();
    if (!ok) return;
    setState(() {
      _voiceQ = '';
      _listening = true;
    });
    _stt.listen(
      localeId: _lang == 'en' ? 'en_IN' : 'hi_IN',
      onResult: (r) {
        if (!mounted) return;
        setState(() => _voiceQ = r.recognizedWords);
        if (r.finalResult) {
          _stopListen();
          _askAI(_voiceQ);
        }
      },
    );
  }

  void _stopListen() {
    _stt.stop();
    if (mounted) {
      setState(() => _listening = false);
    }
  }

  Future<void> _askAI(String q) async {
    if (q.isEmpty) return;
    setState(() => _answerLoading = true);
    try {
      final res = await http
          .post(
            Uri.parse('$_baseUrl/chat'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'message': q,
              'language': _lang,
              'context': 'Disease: $_liveDisease',
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final d = jsonDecode(res.body) as Map<String, dynamic>;
        final a = (d['response'] ?? d['answer'] ?? '').toString();
        if (!mounted) return;
        setState(() {
          _voiceA = a;
          _answerLoading = false;
        });
        await _tts.setLanguage(_ttsLang(_lang));
        setState(() => _speaking = true);
        await _tts.speak(a);
      } else {
        throw Exception('Backend jawab nahi de raha');
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _voiceA = 'Jawab nahi mila. Internet check karo.';
          _answerLoading = false;
        });
      }
    }
  }

  Future<void> _toggleFlash() async {
    _flashOn = !_flashOn;
    try {
      await _cam?.setFlashMode(_flashOn ? FlashMode.torch : FlashMode.off);
    } catch (e) {
      _flashOn = false;
      debugPrint('Flash toggle: $e');
      if (mounted) {
        _showSnack('Flash is device/browser pe available nahi hai.');
      }
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _switchCam() async {
    if (_cameras.length < 2) return;
    _stopLiveDetection();
    _camIdx = (_camIdx + 1) % _cameras.length;
    await _startCam(_camIdx);
    if (_tab == 2) {
      _startLiveDetection();
    }
  }

  void _showHistorySheet() {
    final result = context.read<ScanProvider>().currentResult;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF151515),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'History',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            if (result == null)
              const Text(
                'Abhi tak koi scan result save nahi hai. Ek scan karo aur yahan recent details dikhenge.',
                style: TextStyle(color: Colors.white70, height: 1.5),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.disease,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${result.detectedCrop} • ${result.confidence}% confidence',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      result.description,
                      style:
                          const TextStyle(color: Colors.white70, height: 1.4),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showMenuSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF151515),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MenuTile(
                icon: Icons.cameraswitch_outlined,
                title: 'Switch Camera',
                onTap: () {
                  Navigator.pop(context);
                  _switchCam();
                },
              ),
              _MenuTile(
                icon: Icons.photo_library_outlined,
                title: 'Pick from Gallery',
                onTap: () {
                  Navigator.pop(context);
                  _pickGallery();
                },
              ),
              _MenuTile(
                icon: Icons.language,
                title: 'Choose Language',
                onTap: () {
                  Navigator.pop(context);
                  _showLangSheet();
                },
              ),
              _MenuTile(
                icon: Icons.close,
                title: 'Close Lens',
                onTap: () =>
                    Navigator.popUntil(context, (route) => route.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _liveTimer?.cancel();
    _scanLineCtrl.dispose();
    _tabCtrl.dispose();
    _cam?.dispose();
    _tts.stop();
    _stt.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _stopLiveDetection();
      _cam?.dispose();
    } else if (state == AppLifecycleState.resumed && _cameras.isNotEmpty) {
      _startCam(_camIdx);
      if (_tab == 2) {
        _startLiveDetection();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (_camReady && _cam != null)
            Positioned.fill(child: CameraPreview(_cam!))
          else
            const Positioned.fill(
              child: Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 1.0,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.34),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _scanLineAnim,
              builder: (_, __) => CustomPaint(
                painter: _LensOverlayPainter(
                  tab: _tab,
                  hasResult: _liveHasResult,
                  severity: _liveSeverity,
                  scanLine: _scanLineAnim.value,
                  detecting: _detecting,
                ),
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
                bottom: 10,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.76),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Row(
                children: [
                  _TopActionLabel(
                    icon: _flashOn ? Icons.flash_on : Icons.flash_off,
                    label: _flashOn ? 'Flash ON' : 'Flash OFF',
                    onTap: _toggleFlash,
                    active: _flashOn,
                  ),
                  const Spacer(),
                  const Text(
                    'AgriScan Lens',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const Spacer(),
                  _IconCircle(
                    icon: Icons.history,
                    onTap: _showHistorySheet,
                  ),
                  const SizedBox(width: 8),
                  _IconCircle(
                    icon: Icons.more_vert,
                    onTap: _showMenuSheet,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 58,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: Text(
                  _langs[_lang] ?? '🇮🇳 Hindi',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
          if (_tab == 2 && _liveHasResult)
            Positioned(
              left: 16,
              right: 16,
              bottom: 160,
              child: _LiveResultCard(
                disease: _liveDisease,
                conf: _liveConf,
                severity: _liveSeverity,
                crop: _liveCrop,
                text: _liveText,
                speaking: _speaking,
                onSpeak: () async {
                  if (_speaking) {
                    await _tts.stop();
                    if (mounted) {
                      setState(() => _speaking = false);
                    }
                  } else {
                    await _autoSpeak(_liveDisease, 100);
                  }
                },
                onDetails: _captureAndScan,
              ),
            ),
          if (_tab == 3)
            Positioned(
              left: 16,
              right: 16,
              bottom: 160,
              top: 120,
              child: _VoicePanel(
                listening: _listening,
                question: _voiceQ,
                answer: _voiceA,
                loading: _answerLoading,
                speaking: _speaking,
                onMic: _listening ? _stopListen : _startListen,
                onSpeak: () async {
                  if (_speaking) {
                    await _tts.stop();
                    if (mounted) {
                      setState(() => _speaking = false);
                    }
                  } else if (_voiceA.isNotEmpty) {
                    await _tts.setLanguage(_ttsLang(_lang));
                    if (mounted) {
                      setState(() => _speaking = true);
                    }
                    await _tts.speak(_voiceA);
                  }
                },
              ),
            ),
          if (_tab == 1)
            Positioned(
              left: 16,
              right: 16,
              bottom: 160,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Fasal ya bimari ka naam bolo\nya camera fasal par point karo',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _captureAndScan,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1B5E20),
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      icon: const Icon(Icons.translate),
                      label: const Text('Scan karke Translate karo'),
                    ),
                  ],
                ),
              ),
            ),
          if (_detecting)
            Positioned(
              top: MediaQuery.of(context).padding.top + 90,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF4CAF50),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _tab == 2
                            ? 'Live scan chal raha hai...'
                            : 'AI scan kar raha hai...',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).padding.bottom + 10,
                top: 12,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.95),
                    Colors.black.withValues(alpha: 0.72),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GestureDetector(
                          onTap: _pickGallery,
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Colors.white30, width: 1.5),
                            ),
                            child: const Icon(
                              Icons.photo_library_outlined,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: _analyzing ? null : _captureAndScan,
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Colors.white, width: 3.5),
                            ),
                            child: Container(
                              margin: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _analyzing ? Colors.grey : Colors.white,
                              ),
                              child: _analyzing
                                  ? const Center(
                                      child: SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Color(0xFF1B5E20),
                                        ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.search,
                                      color: Color(0xFF1B5E20),
                                      size: 30,
                                    ),
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: _tab == 2
                              ? () => setState(() => _livePaused = !_livePaused)
                              : _tab == 3
                                  ? (_listening ? _stopListen : _startListen)
                                  : () => _tabCtrl.animateTo(3),
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: _tab == 3 && _listening
                                  ? Colors.red
                                  : Colors.white24,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Colors.white30, width: 1.5),
                            ),
                            child: Icon(
                              _tab == 2
                                  ? (_livePaused
                                      ? Icons.play_arrow
                                      : Icons.pause)
                                  : Icons.mic_none,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _LensTab(
                        icon: Icons.search,
                        label: 'Scan',
                        active: _tab == 0,
                        onTap: () => _tabCtrl.animateTo(0),
                      ),
                      _LensTab(
                        icon: Icons.translate,
                        label: 'Translate',
                        active: _tab == 1,
                        onTap: () => _tabCtrl.animateTo(1),
                      ),
                      _LensTab(
                        icon: Icons.radio_button_checked,
                        label: 'Live',
                        active: _tab == 2,
                        onTap: () => _tabCtrl.animateTo(2),
                        highlight: _tab == 2,
                      ),
                      _LensTab(
                        icon: Icons.mic,
                        label: 'Voice',
                        active: _tab == 3,
                        onTap: () => _tabCtrl.animateTo(3),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showLangSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1C1C1C),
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
              'भाषा चुनें / Language Chuniye:',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _langs.entries.map((e) {
                final sel = _lang == e.key;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _lang = e.key;
                      _liveText = _getT(_liveDisease);
                    });
                    context.read<ScanProvider>().setLanguage(e.key);
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: sel ? const Color(0xFF1B5E20) : Colors.grey[850],
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: sel ? Colors.greenAccent : Colors.grey[700]!,
                      ),
                    ),
                    child: Text(
                      e.value,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                        fontSize: 13,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _LensOverlayPainter extends CustomPainter {
  final int tab;
  final bool hasResult;
  final String severity;
  final double scanLine;
  final bool detecting;

  _LensOverlayPainter({
    required this.tab,
    required this.hasResult,
    required this.severity,
    required this.scanLine,
    required this.detecting,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Color color = hasResult
        ? (severity == 'healthy'
            ? const Color(0xFF4CAF50)
            : severity == 'critical'
                ? const Color(0xFFF44336)
                : const Color(0xFFFF9800))
        : Colors.white;

    final cx = size.width / 2;
    final cy = size.height / 2 - 40;
    final bw = size.width * 0.78;
    final bh = size.height * 0.44;
    final l = cx - bw / 2;
    final t = cy - bh / 2;
    final r = cx + bw / 2;
    final b = cy + bh / 2;
    const c = 28.0;

    final dark = Paint()..color = Colors.black.withValues(alpha: 0.45);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, t), dark);
    canvas.drawRect(Rect.fromLTWH(0, b, size.width, size.height - b), dark);
    canvas.drawRect(Rect.fromLTWH(0, t, l, bh), dark);
    canvas.drawRect(Rect.fromLTWH(r, t, size.width - r, bh), dark);

    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(l, t + c), Offset(l, t), p);
    canvas.drawLine(Offset(l, t), Offset(l + c, t), p);
    canvas.drawLine(Offset(r - c, t), Offset(r, t), p);
    canvas.drawLine(Offset(r, t), Offset(r, t + c), p);
    canvas.drawLine(Offset(l, b - c), Offset(l, b), p);
    canvas.drawLine(Offset(l, b), Offset(l + c, b), p);
    canvas.drawLine(Offset(r - c, b), Offset(r, b), p);
    canvas.drawLine(Offset(r, b), Offset(r, b - c), p);

    if (detecting || tab == 2) {
      final scanY = t + (b - t) * scanLine;
      final gradient = Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            color.withValues(alpha: 0.8),
            color,
            color.withValues(alpha: 0.8),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(l, scanY, bw, 2));
      canvas.drawLine(
        Offset(l + 10, scanY),
        Offset(r - 10, scanY),
        gradient..strokeWidth = 2.0,
      );
    }

    final dot = Paint()..color = color;
    canvas.drawCircle(Offset(cx, cy), 3, dot);
  }

  @override
  bool shouldRepaint(_LensOverlayPainter oldDelegate) {
    return oldDelegate.scanLine != scanLine ||
        oldDelegate.hasResult != hasResult ||
        oldDelegate.severity != severity ||
        oldDelegate.detecting != detecting ||
        oldDelegate.tab != tab;
  }
}

class _LiveResultCard extends StatelessWidget {
  final String disease;
  final String severity;
  final String crop;
  final String text;
  final double conf;
  final bool speaking;
  final VoidCallback onSpeak;
  final VoidCallback onDetails;

  const _LiveResultCard({
    required this.disease,
    required this.conf,
    required this.severity,
    required this.crop,
    required this.text,
    required this.speaking,
    required this.onSpeak,
    required this.onDetails,
  });

  Color get _col => severity == 'healthy'
      ? const Color(0xFF4CAF50)
      : severity == 'critical'
          ? const Color(0xFFF44336)
          : const Color(0xFFFF9800);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _col, width: 1.5),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      disease,
                      style: TextStyle(
                        color: _col,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$crop  •  ${conf.toStringAsFixed(1)}%',
                      style:
                          const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _col.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _col.withValues(alpha: 0.5)),
                ),
                child: Text(
                  severity.toUpperCase(),
                  style: TextStyle(
                    color: _col,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: conf / 100,
              backgroundColor: Colors.white12,
              color: _col,
              minHeight: 4,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              text,
              style: const TextStyle(
                  color: Colors.white, fontSize: 13, height: 1.45),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _CardBtn(
                  icon: speaking ? Icons.stop : Icons.volume_up,
                  label: speaking ? 'Roko' : 'Suno',
                  color: Colors.blue[700]!,
                  onTap: onSpeak,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CardBtn(
                  icon: Icons.open_in_full,
                  label: 'Full Details',
                  color: const Color(0xFF1B5E20),
                  onTap: onDetails,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VoicePanel extends StatelessWidget {
  final bool listening;
  final bool speaking;
  final bool loading;
  final String question;
  final String answer;
  final VoidCallback onMic;
  final VoidCallback onSpeak;

  const _VoicePanel({
    required this.listening,
    required this.speaking,
    required this.loading,
    required this.question,
    required this.answer,
    required this.onMic,
    required this.onSpeak,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: onMic,
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: listening ? Colors.red : const Color(0xFF1B5E20),
                boxShadow: listening
                    ? [
                        BoxShadow(
                          color: Colors.red.withValues(alpha: 0.5),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ]
                    : [],
              ),
              child: Icon(
                listening ? Icons.mic : Icons.mic_none,
                color: Colors.white,
                size: 32,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            listening ? 'Sun raha hoon...' : 'Tap karke poochho',
            style: TextStyle(
              color: listening ? Colors.redAccent : Colors.white70,
              fontSize: 14,
            ),
          ),
          if (question.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Bubble(text: question, isUser: true),
          ],
          if (loading)
            const Padding(
              padding: EdgeInsets.all(8),
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF4CAF50),
              ),
            )
          else if (answer.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Bubble(text: answer, isUser: false),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: onSpeak,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    speaking ? Icons.stop : Icons.volume_up,
                    color: Colors.white70,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    speaking ? 'Roko' : 'Jawab suno',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool isUser;

  const _Bubble({required this.text, required this.isUser});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(maxWidth: 260),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF1B5E20) : Colors.grey[800],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style:
              const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
        ),
      ),
    );
  }
}

class _IconCircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _IconCircle({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.black45,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}

class _TopActionLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  const _TopActionLabel({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? Colors.white.withValues(alpha: 0.18) : Colors.black45,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LensTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool highlight;
  final VoidCallback onTap;

  const _LensTab({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: active
                ? (highlight ? Colors.redAccent : Colors.white)
                : Colors.white38,
            size: 24,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : Colors.white38,
              fontSize: 11,
              fontWeight: active ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 2),
          if (active)
            Container(
              width: 20,
              height: 2,
              decoration: BoxDecoration(
                color: highlight ? Colors.redAccent : Colors.white,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
        ],
      ),
    );
  }
}

class _CardBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _CardBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Icon(icon, color: Colors.white),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      onTap: onTap,
    );
  }
}
