import 'dart:typed_data';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/analysis_result.dart';

class AIAnalyzerService {
  late final GenerativeModel _model;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const int _maxRequestsPerMinute = 15;
  static const String _collectionCache = 'cache_analysis';
  static const String _collectionRateLimit = 'rate_limits';

  AIAnalyzerService() {
    _model = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-2.5-flash',
      generationConfig: GenerationConfig(
        temperature: 0.05,
        topP: 0.95,
        topK: 40,
        maxOutputTokens: 512,
      ),
    );
  }

  static Future<void> initializeAppCheck() async {
    await FirebaseAppCheck.instance.activate(
      androidProvider: AndroidProvider.playIntegrity,
      appleProvider: AppleProvider.deviceCheck,
    );
  }

  String _hashImage(Uint8List bytes) {
    return sha256.convert(bytes).toString();
  }

  String? _currentUid() {
    return FirebaseAuth.instance.currentUser?.uid;
  }

  Future<AnalysisResult> analyzeScreenshot({
    required Uint8List imageBytes,
    String? customPrompt,
  }) async {
    const defaultPrompt = '''
Tu es un expert du Code de la route français. Analyse cette capture d'écran de QCM.

Instructions strictes :
1. Identifie la question et toutes les propositions de réponse (lettres A, B, C, D).
2. Si l'image contient un panneau, un carrefour, une signalisation ou une situation de conduite, analyse-la visuellement.
3. Détermine la ou les bonnes réponses selon le Code de la route français en vigueur.
4. Ne réponds QUE si tu es certain de la réponse. Sinon, indique "INCERTAIN".

Format de réponse STRICT (chaque champ sur une nouvelle ligne) :
QUESTION: [texte complet de la question]
BONNE_REPONSE: [lettre(s) et texte complet de la bonne réponse]
EXPLICATION: [explication en 15 mots maximum]
''';

    final prompt = customPrompt ?? defaultPrompt;

    final uid = _currentUid();
    if (uid != null) {
      final allowed = await _checkRateLimit(uid);
      if (!allowed) {
        return AnalysisResult.error(
          'Limite de rate dépassée (15 requêtes/minute). Patientez.',
        );
      }
    }

    final imageHash = _hashImage(imageBytes);

    if (uid != null) {
      final cached = await _getCached(imageHash);
      if (cached != null) {
        await _recordRequest(uid, imageHash, cached: true);
        return cached;
      }
    }

    try {
      final response = await _model.generateContent([
        Content.multi([
          TextPart(prompt),
          InlineDataPart('image/jpeg', imageBytes),
        ]),
      ]);

      final text = response.text;
      if (text == null || text.isEmpty) {
        return AnalysisResult.error('Aucune réponse de l\'IA');
      }

      final result = AnalysisResult.fromGeminiResponse(text);

      if (uid != null) {
        await _saveToCache(imageHash, text);
        await _recordRequest(uid, imageHash, cached: false);
      }

      return result;
    } catch (e) {
      return AnalysisResult.error('Erreur API Gemini : $e');
    }
  }

  Future<AnalysisResult?> _getCached(String hash) async {
    try {
      final doc = await _firestore.collection(_collectionCache).doc(hash).get();
      if (doc.exists) {
        final response = doc.data()?['response'] as String?;
        if (response != null && response.isNotEmpty) {
          return AnalysisResult.fromGeminiResponse(response);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _saveToCache(String hash, String response) async {
    try {
      await _firestore.collection(_collectionCache).doc(hash).set({
        'response': response,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<bool> _checkRateLimit(String uid) async {
    try {
      final cutoff = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
      final snapshot = await _firestore
          .collection(_collectionRateLimit)
          .doc(uid)
          .collection('requests')
          .where('timestamp', isGreaterThan: cutoff)
          .count()
          .get();

      return (snapshot.count ?? 0) < _maxRequestsPerMinute;
    } catch (_) {
      return true;
    }
  }

  Future<void> _recordRequest(String uid, String hash,
      {bool cached = false}) async {
    try {
      await _firestore
          .collection(_collectionRateLimit)
          .doc(uid)
          .collection('requests')
          .add({
        'hash': hash,
        'timestamp': FieldValue.serverTimestamp(),
        'cached': cached,
      });
    } catch (_) {}
  }
}
