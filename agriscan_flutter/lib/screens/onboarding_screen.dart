import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/scan_provider.dart';
import '../widgets/voice_assistant.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final TextEditingController _nameController = TextEditingController();
  final List<String> _crops = [
    'Wheat', 'Rice', 'Maize', 'Cotton', 'Potato',
    'Tomato', 'Soybean', 'Sugarcane'
  ];
  String _selectedCrop = 'Wheat';
  String _selectedLanguage = 'hi';
  bool _demoMode = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Setup AgriScan')),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Welcome Farmer! 🌾',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Farmer Name',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String>(
              initialValue: _selectedCrop,
              decoration: const InputDecoration(
                labelText: 'Primary Crop',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.grass),
              ),
              items: _crops.map((crop) {
                return DropdownMenuItem(value: crop, child: Text(crop));
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedCrop = val);
              },
            ),
            const SizedBox(height: 20),
            LanguageSelector(
              selected: _selectedLanguage,
              onChanged: (lang) => setState(() => _selectedLanguage = lang),
            ),
            const SizedBox(height: 20),
            SwitchListTile(
              title: const Text('Demo Mode (Offline)'),
              subtitle: const Text('Use simulated analysis without backend server'),
              value: _demoMode,
              activeThumbColor: Colors.green,
              onChanged: (val) {
                setState(() => _demoMode = val);
              },
            ),
            const Spacer(),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1B5E20),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () async {
                final name = _nameController.text.trim();
                if (name.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter your name')),
                  );
                  return;
                }
                
                final provider = Provider.of<ScanProvider>(context, listen: false);
                await provider.saveFarmerData(name, _selectedCrop);
                provider.setLanguage(_selectedLanguage);
                provider.setDemoMode(_demoMode);

                if (!context.mounted) return;
                Navigator.pushReplacementNamed(context, '/home');
              },
              child: const Text('Start Scanning', style: TextStyle(fontSize: 18)),
            ),
          ],
        ),
      ),
    );
  }
}
