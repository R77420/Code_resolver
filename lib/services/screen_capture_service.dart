import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/services.dart';

class ScreenCaptureService {
  static const _channel = MethodChannel('com.coderoute.app/capture');

  Timer? _captureTimer;
  bool _isRunning = false;

  Future<bool> requestPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? false;
    } on PlatformException catch (e) {
      print('Permission error: ${e.message}');
      return false;
    }
  }

  Future<bool> startForegroundService() async {
    try {
      final started =
          await _channel.invokeMethod<bool>('startForegroundService');
      return started ?? false;
    } on PlatformException catch (e) {
      print('Service start error: ${e.message}');
      return false;
    }
  }

  Future<bool> startCapture() async {
    try {
      final started = await _channel.invokeMethod<bool>('startCapture');
      _isRunning = started ?? false;
      return _isRunning;
    } on PlatformException catch (e) {
      print('Capture start error: ${e.message}');
      return false;
    }
  }

  void startPeriodicCapture({
    Duration interval = const Duration(seconds: 3),
    required void Function(Uint8List frame) onFrame,
  }) {
    _captureTimer?.cancel();
    _captureTimer = Timer.periodic(interval, (_) async {
      if (!_isRunning) return;
      try {
        final frame =
            await _channel.invokeMethod<Uint8List>('captureCurrentFrame');
        if (frame != null && frame.isNotEmpty) {
          onFrame(frame);
        }
      } catch (e) {
        print('Periodic capture error: $e');
      }
    });
  }

  Future<void> stopCapture() async {
    _captureTimer?.cancel();
    _captureTimer = null;
    _isRunning = false;
    try {
      await _channel.invokeMethod('stopCapture');
    } catch (_) {}
  }

  Future<void> stopForegroundService() async {
    await stopCapture();
    try {
      await _channel.invokeMethod('stopForegroundService');
    } catch (_) {}
  }

  void dispose() {
    stopForegroundService();
  }
}
