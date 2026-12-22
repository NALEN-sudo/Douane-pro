/// Navigateur : la version Web est toujours la dernière publiée ; rien à
/// télécharger ni à installer.
bool get estAndroid => false;

bool get verificationAutorisee => false;

String get versionDart => '';

Future<String> dossierTelechargement() async => throw UnsupportedError('Pas de fichiers dans le navigateur');

Future<void> ecrireFichier(String chemin, Stream<List<int>> flux) async =>
    throw UnsupportedError('Pas de fichiers dans le navigateur');

Future<void> supprimerFichier(String chemin) async {}

Future<String?> ouvrirInstallateur(String chemin) async => 'Installation impossible dans le navigateur';
