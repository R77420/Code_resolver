import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/access_code_service.dart';

class AccessCodeScreen extends StatefulWidget {
  final VoidCallback onSuccess;
  const AccessCodeScreen({super.key, required this.onSuccess});

  @override
  State<AccessCodeScreen> createState() => _AccessCodeScreenState();
}

class _AccessCodeScreenState extends State<AccessCodeScreen> {
  final _controller = TextEditingController();
  bool _loading = false;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_controller.text.length != 4) return;
    setState(() { _loading = true; _error = null; });
    final ok = await AccessCodeService.verify(_controller.text);
    setState(() => _loading = false);
    if (ok) {
      widget.onSuccess();
    } else {
      setState(() { _error = 'Code incorrect'; });
      _controller.clear();
    }
  }

  Future<void> _requestNewCode() async {
    setState(() { _sending = true; _error = null; });
    await AccessCodeService.sendNewCode();
    setState(() { _sending = false; });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nouveau code envoyé par SMS')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline, size: 64, color: Colors.blueAccent),
                const SizedBox(height: 24),
                const Text(
                  'Code Route IA',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Entrez votre code à 4 chiffres',
                  style: TextStyle(color: Colors.white54),
                ),
                const SizedBox(height: 40),
                TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  textAlign: TextAlign.center,
                  obscureText: true,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(fontSize: 32, letterSpacing: 12),
                  decoration: InputDecoration(
                    counterText: '',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    errorText: _error,
                  ),
                  onChanged: (v) { if (v.length == 4) _verify(); },
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[700],
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _loading ? null : _verify,
                    child: _loading
                        ? const CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                        : const Text('Valider', style: TextStyle(fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: _sending ? null : _requestNewCode,
                  child: _sending
                      ? const Text('Envoi en cours...')
                      : const Text('Recevoir un nouveau code'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
