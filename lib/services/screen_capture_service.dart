import 'dart:async';
import 'dart:typed_data';
import 'package:photo_manager/photo_manager.dart';
import 'package:image/image.dart' as img;

class ScreenCaptureService {
  Timer? _timer;
  AssetEntity? _lastScreenshot;
  bool _isRunning = false;

  Future<bool> requestPermission() async {
    final result = await PhotoManager.requestPermissionExtend();
    print('[ScreenCapture] Permission: ${result.name} (isAuth=${result.isAuth})');
    return result.isAuth;
  }

  Future<void> startWatching({
    required void Function(Uint8List imageBytes) onNewScreenshot,
  }) async {
    _isRunning = true;
    _lastScreenshot = await _getLatestScreenshot();
    print('[ScreenCapture] Démarrage — dernier connu: ${_lastScreenshot?.id ?? "aucun"}');

    _timer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (!_isRunning) return;
      final latest = await _getLatestScreenshot();
      if (latest == null) return;

      if (_lastScreenshot == null || latest.id != _lastScreenshot!.id) {
        print('[ScreenCapture] Nouveau screenshot: ${latest.id}');
        _lastScreenshot = latest;
        final raw = await latest.originBytes;
        if (raw != null && raw.isNotEmpty) {
          final compressed = await _compress(raw);
          onNewScreenshot(compressed);
        }
      }
    });
  }

  Future<Uint8List> _compress(Uint8List raw) async {
    final before = raw.length;
    var decoded = img.decodeImage(raw);
    if (decoded == null) {
      print('[ScreenCapture] Impossible de décoder l\'image, envoi brut');
      return raw;
    }
    // Redimensionne si plus large que 1024px
    if (decoded.width > 1024 || decoded.height > 1024) {
      decoded = img.copyResize(
        decoded,
        width: decoded.width > decoded.height ? 1024 : -1,
        height: decoded.height >= decoded.width ? 1024 : -1,
      );
    }
    final result = Uint8List.fromList(img.encodeJpg(decoded, quality: 70));
    final after = result.length;
    print('[ScreenCapture] Compression: ${(before / 1024).toStringAsFixed(0)} KB → ${(after / 1024).toStringAsFixed(0)} KB');
    return result;
  }

  Future<AssetEntity?> _getLatestScreenshot() async {
    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      filterOption: FilterOptionGroup(
        imageOption: const FilterOption(needTitle: true),
      ),
    );

    AssetPathEntity? target;
    for (final album in albums) {
      final name = album.name.toLowerCase();
      if (name == 'recents' || name == 'récents' || name == 'all photos') {
        target = album;
        break;
      }
    }
    target ??= albums.isNotEmpty ? albums.first : null;
    if (target == null) return null;

    final assets = await target.getAssetListRange(start: 0, end: 1);
    return assets.isNotEmpty ? assets.first : null;
  }

  void stop() {
    _isRunning = false;
    _timer?.cancel();
    _timer = null;
  }

  void dispose() => stop();
}
