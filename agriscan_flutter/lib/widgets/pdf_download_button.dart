import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import '../models/analysis_result.dart';
import '../services/api_service.dart';

class PdfDownloadButton extends StatefulWidget {
  final AnalysisResult analysisResult;

  const PdfDownloadButton({super.key, required this.analysisResult});

  @override
  State<PdfDownloadButton> createState() => _PdfDownloadButtonState();
}

class _PdfDownloadButtonState extends State<PdfDownloadButton> {
  bool _isLoading = false;

  Future<void> _downloadPdf() async {
    setState(() => _isLoading = true);

    try {
      final res = widget.analysisResult;

      final payload = {
        "farmer": res.farm.farmerName,
        "crop": res.farm.cropType,
        "timestamp": DateTime.now().toIso8601String(),
        "gps": {
          "lat": res.farm.location.split(',')[0],
          "lon": res.farm.location.split(',')[1]
        },
        "plant_health": {
          "health_score": res.summary.healthScore,
          "nitrogen": res.plantHealth.npk.nitrogen.status,
          "phosphorus": res.plantHealth.npk.phosphorus.status,
          "potassium": res.plantHealth.npk.potassium.status,
        },
        "disease_detection": res.diseaseDetection
            .map((d) => {
                  "disease": d.label,
                  "confidence": d.confidence,
                  "severity": d.severity,
                  "treatment": d.treatment,
                })
            .toList(),
        "recommendations": res.recommendations.toJson(),
        "weather": {
          "temp_c": res.weather.tempC,
          "humidity_pct": res.weather.humidityPct,
          "condition": res.weather.condition,
        },
        "yield_prediction": {
          "predicted_yield": res.yieldPrediction.predictedYield,
          "potential_loss_pct": res.yieldPrediction.potentialLossPct,
          "economic_loss_inr": res.yieldPrediction.economicLossInr,
          "unit": res.yieldPrediction.unit,
        }
      };

      final response = await http.post(
        Uri.parse('${ApiService.baseUrl}/report/pdf'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        final bytes = response.bodyBytes;
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/agriscan_report.pdf');
        await file.writeAsBytes(bytes);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('📄 Report saved to Documents!')),
        );

        // Try opening it
        OpenFilex.open(file.path);
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error downloading PDF: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? const Center(child: CircularProgressIndicator())
        : OutlinedButton.icon(
            onPressed: _downloadPdf,
            icon: const Icon(Icons.picture_as_pdf, color: Colors.deepOrange),
            label: const Text('Download PDF Report 📄',
                style: TextStyle(color: Colors.deepOrange)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.deepOrange),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          );
  }
}
