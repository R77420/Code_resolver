import 'dart:async';
import 'dart:typed_data';
import 'package:photo_manager/photo_manager.dart';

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
    print('[ScreenCapture] Démarrage — dernier screenshot connu: ${_lastScreenshot?.id ?? "aucun"}');

    _timer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (!_isRunning) return;
      final latest = await _getLatestScreenshot();
      if (latest == null) return;

      if (_lastScreenshot == null || latest.id != _lastScreenshot!.id) {
        print('[ScreenCapture] Nouveau screenshot: ${latest.id}');
        _lastScreenshot = latest;
        final bytes = await latest.originBytes;
        if (bytes != null && bytes.isNotEmpty) {
          print('[ScreenCapture] Image: ${bytes.length} octets — envoi IA');
          onNewScreenshot(bytes);
        }
      }
    });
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
    // Fallback : premier album de la liste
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
