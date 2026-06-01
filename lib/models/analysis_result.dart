class AnalysisResult {
  final String rawText;
  final String question;
  final String answer;
  final String explanation;
  final DateTime timestamp;
  final bool success;
  final String? errorMessage;

  AnalysisResult({
    required this.rawText,
    required this.question,
    required this.answer,
    required this.explanation,
    required this.timestamp,
    this.success = true,
    this.errorMessage,
  });

  factory AnalysisResult.error(String message) {
    return AnalysisResult(
      rawText: '',
      question: '',
      answer: '',
      explanation: '',
      timestamp: DateTime.now(),
      success: false,
      errorMessage: message,
    );
  }

  factory AnalysisResult.fromGeminiResponse(String response) {
    // Format: "RÉPONSES: A, D | EXPLICATION: texte"
    String answer = '';
    String explanation = '';

    final pipeIndex = response.indexOf('|');
    if (pipeIndex != -1) {
      final left = response.substring(0, pipeIndex);
      final right = response.substring(pipeIndex + 1);
      answer = _extractAfterColon(left);
      explanation = _extractAfterColon(right);
    } else {
      // Fallback : pas de pipe, on cherche juste RÉPONSES ou RÉPONSE
      answer = _extractAfterColon(response);
    }

    return AnalysisResult(
      rawText: response,
      question: '',
      answer: answer,
      explanation: explanation,
      timestamp: DateTime.now(),
    );
  }

  static String _extractAfterColon(String text) {
    final colonIndex = text.indexOf(':');
    if (colonIndex == -1) return text.trim();
    return text.substring(colonIndex + 1).trim();
  }

  @override
  String toString() => '$answer — $explanation';
}
