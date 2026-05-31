import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

@pragma('vm:entry-point')
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OverlayApp());
}

class OverlayApp extends StatelessWidget {
  const OverlayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: const OverlayScreen(),
    );
  }
}

class OverlayScreen extends StatefulWidget {
  const OverlayScreen({super.key});

  @override
  State<OverlayScreen> createState() => _OverlayScreenState();
}

class _OverlayScreenState extends State<OverlayScreen> {
  String _answer = '';
  String _explanation = '';
  bool _loading = false;
  String? _error;

  StreamSubscription? _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = FlutterOverlayWindow.overlayListener.listen(_onData);
    FlutterOverlayWindow.sendDataToFlutter({'type': 'ready'});
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _onData(dynamic data) {
    if (data is! Map) return;
    setState(() {
      _loading = data['type'] == 'loading';
      _error = data['type'] == 'error' ? data['message'] as String? : null;
      if (data['type'] == 'result') {
        _answer = data['answer'] as String? ?? '';
        _explanation = data['explanation'] as String? ?? '';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xF002112B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.blueAccent, width: 1.5),
        ),
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 14, height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.amberAccent),
          ),
          SizedBox(width: 8),
          Text('Analyse...', style: TextStyle(color: Colors.amberAccent, fontSize: 13)),
        ],
      );
    }

    if (_error != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12), maxLines: 2),
          ),
        ],
      );
    }

    if (_answer.isEmpty) {
      return const Text('En attente de QCM...', style: TextStyle(color: Colors.grey, fontSize: 13));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_answer,
            style: const TextStyle(
                color: Colors.greenAccent, fontSize: 14, fontWeight: FontWeight.bold)),
        if (_explanation.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(_explanation,
              style: const TextStyle(color: Colors.white70, fontSize: 11), maxLines: 2),
        ],
      ],
    );
  }
}
