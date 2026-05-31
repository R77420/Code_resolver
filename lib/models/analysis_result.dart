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
    final question = _extractField(response, 'QUESTION');
    final answer = _extractField(response, 'BONNE_REPONSE');
    final explanation = _extractField(response, 'EXPLICATION');

    return AnalysisResult(
      rawText: response,
      question: question,
      answer: answer,
      explanation: explanation,
      timestamp: DateTime.now(),
    );
  }

  static String _extractField(String text, String fieldName) {
    final pattern = RegExp('$fieldName\\s*:\\s*(.+?)(?=\\n|\\r|\\Z)',
        caseSensitive: false, dotAll: false);
    final match = pattern.firstMatch(text);
    if (match != null) {
      return match.group(1)?.trim() ?? '';
    }
    return '';
  }

  @override
  String toString() => '$answer — $explanation';
}
