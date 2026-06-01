import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) throw UnsupportedError('Web not supported');
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyD60Y9QL3CEKj7BPPVvVHg-XIg6V6u1oiA',
    appId: '1:631336621228:ios:8a2fed921505b239407b09',
    messagingSenderId: '631336621228',
    projectId: 'code-route-ia',
    storageBucket: 'code-route-ia.firebasestorage.app',
    iosBundleId: 'com.coderoute.codeRouteIa',
  );
}
