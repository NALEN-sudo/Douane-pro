/// Parties de la mise à jour qui dépendent de la plate-forme : fichiers et
/// installateur Android (natif), rien dans le navigateur.
library;

export 'mise_a_jour_io.dart' if (dart.library.js_interop) 'mise_a_jour_web.dart';
