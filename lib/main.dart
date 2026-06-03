import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'firebase_options.dart';
import 'screens/access_code_screen.dart';
import 'screens/history_screen.dart';
import 'services/screen_capture_service.dart';
import 'services/ai_analyzer_service.dart';
import 'services/notification_service.dart';
import 'services/history_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  await NotificationService.initialize();

  // Demande explicite de permission iOS en release
  final granted = await FlutterLocalNotificationsPlugin()
      .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
      ?.requestPermissions(alert: true, badge: true, sound: true);
  print('[Notifications] Permission accordée: $granted');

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
      home: const _AppGate(),
    );
  }
}

class _AppGate extends StatefulWidget {
  const _AppGate();

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  bool _unlocked = false;

  @override
  Widget build(BuildContext context) {
    if (!_unlocked) {
      return AccessCodeScreen(onSuccess: () => setState(() => _unlocked = true));
    }
    return const MainScreen();
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final _captureService = ScreenCaptureService();
  final _aiService = AIAnalyzerService();

  bool _isActive = false;
  bool _analyzing = false;
  int _questionsAnalyzed = 0;
  String? _errorMessage;

  @override
  void dispose() {
    _captureService.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_isActive) {
      _captureService.stop();
      setState(() {
        _isActive = false;
        _analyzing = false;
        _errorMessage = null;
      });
      return;
    }

    final granted = await _captureService.requestPermission();
    if (!granted) {
      setState(() {
        _errorMessage = 'Permission Photos refusée. Autorisez dans les Réglages.';
      });
      return;
    }

    setState(() { _isActive = true; _errorMessage = null; });

    await _captureService.startWatching(onNewScreenshot: _onNewScreenshot);
  }

  Future<void> _onNewScreenshot(Uint8List bytes) async {
    setState(() => _analyzing = true);
    final result = await _aiService.analyzeScreenshot(imageBytes: bytes);
    setState(() {
      _analyzing = false;
      if (result.success) _questionsAnalyzed++;
    });

    if (result.success) {
      await HistoryService.save(
        reponses: result.answer,
        explication: result.explanation,
      );
      print('[Notification] Appel notification service — réponse="${result.answer}" explication="${result.explanation}"');
      await NotificationService.showResult(
        id: _questionsAnalyzed,
        answer: result.answer,
        explanation: result.explanation,
      );
    } else {
      print('[Notification] Résultat échoué — pas de notification. Erreur: ${result.errorMessage}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Code Route IA'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Historique',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HistoryScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Code Route IA',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Faites un screenshot → l\'IA répond',
                  style: TextStyle(color: Colors.white54, fontSize: 14),
                ),
                const SizedBox(height: 64),
                _buildStatusDot(),
                const SizedBox(height: 24),
                _buildStatusText(),
                const SizedBox(height: 48),
                _buildMainButton(),
                const SizedBox(height: 32),
                _buildCounter(),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 24),
                  Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusDot() {
    Color color;
    if (_errorMessage != null) {
      color = Colors.red;
    } else if (_analyzing) {
      color = Colors.amber;
    } else if (_isActive) {
      color = Colors.green;
    } else {
      color = Colors.grey;
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: _isActive
            ? [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 12, spreadRadius: 4)]
            : [],
      ),
    );
  }

  Widget _buildStatusText() {
    final String text;
    if (_errorMessage != null) {
      text = 'Erreur';
    } else if (_analyzing) {
      text = 'Analyse en cours...';
    } else if (_isActive) {
      text = 'En attente d\'un screenshot...';
    } else {
      text = 'Inactif';
    }
    return Text(text, style: const TextStyle(fontSize: 16, color: Colors.white70));
  }

  Widget _buildMainButton() {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: _isActive ? Colors.red[800] : Colors.blue[700],
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: _toggle,
        child: Text(
          _isActive ? 'Désactiver l\'assistant' : 'Activer l\'assistant',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildCounter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.check_circle_outline, color: Colors.green, size: 20),
        const SizedBox(width: 8),
        Text(
          '$_questionsAnalyzed question${_questionsAnalyzed != 1 ? 's' : ''} analysée${_questionsAnalyzed != 1 ? 's' : ''}',
          style: const TextStyle(color: Colors.white60, fontSize: 15),
        ),
      ],
    );
  }
}
