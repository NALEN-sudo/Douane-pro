/// Ouverture du stockage, selon la plate-forme : fichiers locaux (Android, iOS,
/// Windows) ou WebAssembly et IndexedDB (navigateur).
library;

export 'ouverture_native.dart' if (dart.library.js_interop) 'ouverture_web.dart';
