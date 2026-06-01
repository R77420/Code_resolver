import 'package:cloud_firestore/cloud_firestore.dart';

class AnalysisEntry {
  final String id;
  final DateTime timestamp;
  final String reponses;
  final String explication;

  AnalysisEntry({
    required this.id,
    required this.timestamp,
    required this.reponses,
    required this.explication,
  });

  factory AnalysisEntry.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AnalysisEntry(
      id: doc.id,
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      reponses: data['reponses'] as String? ?? '',
      explication: data['explication'] as String? ?? '',
    );
  }
}

class HistoryService {
  static final _col = FirebaseFirestore.instance.collection('analyses');

  static Future<void> save({
    required String reponses,
    required String explication,
  }) async {
    try {
      await _col.add({
        'timestamp': FieldValue.serverTimestamp(),
        'reponses': reponses,
        'explication': explication,
      });
    } catch (e) {
      print('[History] Erreur sauvegarde: $e');
    }
  }

  static Stream<List<AnalysisEntry>> stream() {
    return _col
        .orderBy('timestamp', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs.map(AnalysisEntry.fromDoc).toList());
  }
}
