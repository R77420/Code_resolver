import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'services/screen_capture_service.dart';
import 'services/ai_analyzer_service.dart';
import 'services/notification_service.dart';
import 'models/analysis_result.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CodeRouteApp());
}

class CodeRouteApp extends StatelessWidget {
  const CodeRouteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Code Route IA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const MainScreen(),
    );
  }
}

enum AppState { idle, capturing, analyzing, error }

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final _captureService = ScreenCaptureService();
  final _aiService = AIAnalyzerService();

  AppState _state = AppState.idle;
  String _statusText = 'Prêt';
  int _framesAnalyzed = 0;
  AnalysisResult? _lastResult;

  @override
  void dispose() {
    _captureService.dispose();
    super.dispose();
  }

  Future<void> _startCaptureLoop() async {
    setState(() {
      _state = AppState.capturing;
      _statusText = 'Demande de permission...';
    });

    if (Platform.isAndroid) {
      final permission = await _captureService.requestPermission();
      if (!permission) {
        _setError('Permission MediaProjection refusée');
        return;
      }

      await _captureService.startForegroundService();
      await _captureService.startCapture();

      setState(() => _statusText = 'Capture active');

      await FlutterOverlayWindow.showOverlay(
        height: 160,
        width: 340,
        alignment: OverlayAlignment.bottomCenter,
        flag: OverlayFlag.defaultFlag,
        enableDrag: true,
        positionGravity: PositionGravity.auto,
        overlayTitle: 'Code Route IA',
        overlayContent: 'Analyse QCM en cours',
      );
    } else {
      await NotificationService.initialize();
      setState(() => _statusText = 'Capture active (iOS)');
    }

    _captureService.startPeriodicCapture(
      interval: const Duration(seconds: 3),
      onFrame: _onFrameCaptured,
    );
  }

  Future<void> _onFrameCaptured(Uint8List frameBytes) async {
    setState(() {
      _state = AppState.analyzing;
      _statusText = 'Analyse...';
    });

    if (Platform.isAndroid) {
      await FlutterOverlayWindow.shareData({'type': 'loading'});
    }

    final result = await _aiService.analyzeScreenshot(imageBytes: frameBytes);

    setState(() {
      _framesAnalyzed++;
      _lastResult = result;
      _state = AppState.capturing;
      _statusText = 'Capture active - $_framesAnalyzed analyses';
    });

    if (Platform.isIOS) {
      if (result.success) {
        await NotificationService.showResult(
          id: _framesAnalyzed,
          answer: result.answer,
          explanation: result.explanation,
        );
      }
    } else {
      await FlutterOverlayWindow.shareData({
        if (result.success) ...{
          'type': 'result',
          'answer': result.answer,
          'question': result.question,
          'explanation': result.explanation,
        } else ...{
          'type': 'error',
          'message': result.errorMessage ?? 'Erreur inconnue',
        },
      });
    }
  }

  void _setError(String message) {
    setState(() {
      _state = AppState.error;
      _statusText = message;
    });
  }

  Future<void> _stopCapture() async {
    if (_state == AppState.idle) return;
    await _captureService.stopForegroundService();
    if (Platform.isAndroid) {
      await FlutterOverlayWindow.closeOverlay();
    }
    setState(() {
      _state = AppState.idle;
      _statusText = 'Arrêté';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Code Route IA')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildStatusIndicator(),
            const SizedBox(height: 32),
            _buildActionButton(),
            if (_lastResult != null) ...[
              const SizedBox(height: 24),
              _buildLastResult(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusIndicator() {
    final Color color;
    switch (_state) {
      case AppState.idle:
        color = Colors.grey;
      case AppState.capturing:
        color = Colors.green;
      case AppState.analyzing:
        color = Colors.amber;
      case AppState.error:
        color = Colors.red;
    }
    return Column(
      children: [
        Icon(
          _state == AppState.idle
              ? Icons.radio_button_unchecked
              : Icons.fiber_manual_record,
          color: color,
          size: 48,
        ),
        const SizedBox(height: 12),
        Text(_statusText, style: TextStyle(color: color, fontSize: 16)),
      ],
    );
  }

  Widget _buildActionButton() {
    return ElevatedButton.icon(
      onPressed:
          _state == AppState.idle ? _startCaptureLoop : _stopCapture,
      icon: Icon(
        _state == AppState.idle ? Icons.play_arrow : Icons.stop,
      ),
      label: Text(
        _state == AppState.idle ? 'Démarrer la capture' : 'Arrêter',
      ),
    );
  }

  Widget _buildLastResult() {
    final r = _lastResult!;
    return Card(
      color: Colors.grey[900],
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Dernière analyse',
                style: TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 8),
            if (r.question.isNotEmpty)
              Text(r.question, style: const TextStyle(fontSize: 14)),
            if (r.answer.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(r.answer,
                  style: const TextStyle(
                    color: Colors.greenAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  )),
            ],
            if (r.explanation.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(r.explanation,
                  style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}
