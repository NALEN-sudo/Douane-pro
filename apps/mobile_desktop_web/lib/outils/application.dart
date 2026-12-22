/// Nom et version de l'application (version à tenir alignée sur pubspec.yaml).
const nomApplication = 'Douane Guinée Pro';
const versionApplication = '0.9.0';

/// Canal de distribution, fixé à la compilation (`--dart-define=CANAL=play`) :
/// `github` pour les APK publiés sur GitHub, qui se mettent à jour depuis
/// l'application ; `play` pour Google Play, qui assure seul les mises à jour.
const canalCompilation = String.fromEnvironment('CANAL', defaultValue: 'github');

/// Fiche de l'application sur Google Play.
const lienGooglePlay = 'https://play.google.com/store/apps/details?id=com.douaneguineepro.app';

/// Politique de confidentialité (page publique du dépôt).
const lienPolitiqueConfidentialite = 'https://github.com/NALEN-sudo/Douane-pro/blob/main/POLITIQUE_CONFIDENTIALITE.md';

/// Auteur et titulaire des droits sur l'application (code, conception, présentation).
const auteurApplication = 'NALEN KEITA';
const telephoneAuteur = '+224 622 26 02 00';
const mentionCopyright = '© 2026 NALEN KEITA';
const mentionDroits = '© 2026 NALEN KEITA. Tous droits réservés.';

/// Ligne ajoutée aux textes copiés, partagés ou exportés.
const signatureApplication = '$nomApplication — $mentionCopyright';

/// Appel téléphonique vers l'auteur (lien « tel: », sans espaces).
final lienTelephoneAuteur = Uri(scheme: 'tel', path: telephoneAuteur.replaceAll(' ', ''));
