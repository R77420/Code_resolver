import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server/gmail.dart';

class AccessCodeService {
  static final _col = FirebaseFirestore.instance.collection('access_codes');

  static String _generateCode() {
    final rng = Random.secure();
    return (1000 + rng.nextInt(9000)).toString();
  }

  static Future<String> _getOrCreateCode() async {
    final cutoff = DateTime.now().subtract(const Duration(hours: 1));
    final snap = await _col
        .orderBy('timestamp', descending: true)
        .limit(1)
        .get();

    if (snap.docs.isNotEmpty) {
      final doc = snap.docs.first;
      final ts = (doc['timestamp'] as Timestamp).toDate();
      if (ts.isAfter(cutoff)) {
        return doc['code'] as String;
      }
    }

    final code = _generateCode();
    await _col.add({
      'code': code,
      'timestamp': FieldValue.serverTimestamp(),
    });
    await _sendEmail(code);
    return code;
  }

  static Future<void> _sendEmail(String code) async {
    final user = dotenv.env['GMAIL_USER'] ?? '';
    final password = dotenv.env['GMAIL_APP_PASSWORD'] ?? '';
    final recipient = dotenv.env['RECIPIENT_EMAIL'] ?? user;

    final smtpServer = gmail(user, password);
    final message = Message()
      ..from = Address(user, 'Code Route IA')
      ..recipients.add(recipient)
      ..subject = '🔑 Code d\'accès: $code'
      ..text = 'Votre code d\'accès est : $code\nValable 1 heure.';

    try {
      await send(message, smtpServer);
      print('[AccessCode] Email envoyé à $recipient');
    } catch (e) {
      print('[AccessCode] Erreur email: $e');
    }
  }

  static Future<bool> verify(String input) async {
    final expected = await _getOrCreateCode();
    return input.trim() == expected;
  }

  static Future<void> sendNewCode() async {
    final code = _generateCode();
    await _col.add({
      'code': code,
      'timestamp': FieldValue.serverTimestamp(),
    });
    await _sendEmail(code);
  }
}
