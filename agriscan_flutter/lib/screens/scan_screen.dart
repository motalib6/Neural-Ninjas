import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:typed_data';
import '../providers/scan_provider.dart';
import 'result_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;
  String _source = 'phone';  // phone / drone
  String _cropInput = '';     // User can type or leave auto
  bool _analyzing = false;
  String _analysisStep = '';
  double? _lat, _lng;
  String _state = 'Punjab';

  final _picker = ImagePicker();
  final _cropCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _getLocation();
  }

  Future<void> _getLocation() async {
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium);
      _lat = pos.latitude;
      _lng = pos.longitude;

      final placemarks = await placemarkFromCoordinates(
          pos.latitude, pos.longitude);
      if (placemarks.isNotEmpty) {
        setState(() {
          _state = placemarks.first.administrativeArea
                   ?? 'Punjab';
        });
      }
    } catch (_) {
      _lat = 28.6139; _lng = 77.2090;
    }
  }

  Future<void> _pickImage(ImageSource src) async {
    try {
      final xFile = await _picker.pickImage(
          source: src, imageQuality: 85,
          maxWidth: 1024, maxHeight: 1024);
      if (xFile != null) {
        final bytes = await xFile.readAsBytes();
        setState(() {
          _selectedImage = xFile;
          _selectedImageBytes = bytes;
        });
      }
    } catch (e) {
      _showError('Image pick error: $e');
    }
  }

  Future<void> _analyze() async {
    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pehle image choose karo!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _analyzing = true;
      _analysisStep = '📸 Image process ho rahi hai...';
    });

    try {
      final scanProvider = context.read<ScanProvider>();

      // Step indicators
      setState(() =>
          _analysisStep = '🤖 AI disease detect kar rahi hai...');

      // API call
      await scanProvider.scanImage(
        imageFile: File(_selectedImage!.path),
        cropType:  _cropInput.isEmpty ? 'auto' : _cropInput,
        lat:       _lat ?? 20.2961,
        lng:       _lng ?? 85.8245,
        state:     _state.isEmpty ? 'Odisha' : _state,
        source:    _source,
      );

      setState(() => _analyzing = false);

      // ✅ Result check KARO navigate se PEHLE
      if (scanProvider.error.isNotEmpty) {
        // Error show karo
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '❌ ${scanProvider.error}',
                maxLines: 3,
              ),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
        return;
      }

      if (scanProvider.currentResult == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                '❌ Result nahi mila. Backend check karo!'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // ✅ Result hai — navigate karo
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => const ResultScreen()),
        );
      }

    } catch (e) {
      setState(() => _analyzing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg),
          backgroundColor: Colors.red));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('🌾 Fasal Scan Karo'),
        backgroundColor: const Color(0xFF1B5E20),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [

            // ── IMAGE SOURCE SELECT ───────────────
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('📷 Image Source Chuniye:',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _source = 'phone'),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _source == 'phone'
                                  ? const Color(0xFF1B5E20)
                                  : Colors.grey[100],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _source == 'phone'
                                    ? const Color(0xFF1B5E20)
                                    : Colors.grey[300]!,
                              ),
                            ),
                            child: Column(children: [
                              const Text('📱', style: TextStyle(fontSize: 32)),
                              const SizedBox(height: 6),
                              Text('Phone',
                                  style: TextStyle(
                                      color: _source=='phone'
                                          ? Colors.white
                                          : Colors.black87,
                                      fontWeight: FontWeight.bold)),
                            ]),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _source = 'drone'),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _source == 'drone'
                                  ? const Color(0xFF1B5E20)
                                  : Colors.grey[100],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _source == 'drone'
                                    ? const Color(0xFF1B5E20)
                                    : Colors.grey[300]!,
                              ),
                            ),
                            child: Column(children: [
                              const Text('🚁', style: TextStyle(fontSize: 32)),
                              const SizedBox(height: 6),
                              Text('Drone',
                                  style: TextStyle(
                                      color: _source=='drone'
                                          ? Colors.white
                                          : Colors.black87,
                                      fontWeight: FontWeight.bold)),
                            ]),
                          ),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // ── IMAGE PICK BUTTONS ────────────────
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _source == 'drone'
                          ? '🚁 Drone Image Upload Karo:'
                          : '📸 Photo Khincho ya Gallery Se:',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15),
                    ),
                    const SizedBox(height: 8),

                    // What images are accepted info
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '✅ Koi bhi image chalegi:\n'
                        '🌾 Wheat/Rice/Maize farm · 🌸 Flowers\n'
                        '🍃 Leaf closeup · 🌳 Tree/Sapling\n'
                        '🚁 Aerial drone farm view',
                        style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF1B5E20)),
                      ),
                    ),

                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _pickImage(ImageSource.camera),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1B5E20),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          icon: const Icon(Icons.camera_alt),
                          label: const Text('Camera'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _pickImage(ImageSource.gallery),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue[700],
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Gallery'),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // ── IMAGE PREVIEW ─────────────────────
            if (_selectedImage != null)
              Card(
                clipBehavior: Clip.antiAlias,
                child: Stack(children: [
                  if (_selectedImageBytes != null)
                    Image.memory(
                      _selectedImageBytes!,
                      width: double.infinity,
                      height: 240,
                      fit: BoxFit.cover,
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      height: 240,
                      child: ColoredBox(color: Colors.grey.shade200),
                    ),
                  Positioned(
                    top: 8, right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _source == 'drone'
                            ? Colors.blue.withOpacity(0.9)
                            : Colors.green.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _source == 'drone'
                            ? '🚁 Drone Image'
                            : '📱 Phone Image',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8, left: 8,
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _selectedImage = null;
                        _selectedImageBytes = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close,
                            color: Colors.white, size: 18),
                      ),
                    ),
                  ),
                ]),
              ),

            const SizedBox(height: 12),

            // ── OPTIONAL CROP INPUT ───────────────
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🌱 Fasal Ka Naam (Optional):',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _cropCtrl,
                      onChanged: (v) => setState(() => _cropInput = v),
                      decoration: InputDecoration(
                        hintText: 'Khali chhodo — AI auto detect karega',
                        prefixIcon: const Icon(Icons.grass),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                        suffixIcon: _cropInput.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _cropCtrl.clear();
                                  setState(() => _cropInput = '');
                                })
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ── ANALYZE BUTTON ────────────────────
            ElevatedButton.icon(
              onPressed: (_selectedImage == null || _analyzing)
                  ? null
                  : _analyze,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1B5E20),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: _analyzing
                  ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white))
                  : const Icon(Icons.biotech, size: 26),
              label: Text(
                _analyzing ? _analysisStep : '🔍 AI Se Analysis Karo',
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold),
              ),
            ),

            // Location info
            const SizedBox(height: 12),
            if (_lat != null)
              Center(
                child: Text(
                  '📍 Location: $_state '
                  '(${_lat!.toStringAsFixed(2)}, '
                  '${_lng!.toStringAsFixed(2)})',
                  style: TextStyle(
                      fontSize: 11, color: Colors.grey[500]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
