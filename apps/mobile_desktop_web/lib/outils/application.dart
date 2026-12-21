/// Nom et version de l'application (version à tenir alignée sur pubspec.yaml).
const nomApplication = 'Douane Guinée Pro';
const versionApplication = '0.7.1';

/// Auteur et titulaire des droits sur l'application (code, conception, présentation).
const auteurApplication = 'NALEN KEITA';
const telephoneAuteur = '+224 622 26 02 00';
const mentionCopyright = '© 2026 NALEN KEITA';
const mentionDroits = '© 2026 NALEN KEITA. Tous droits réservés.';

/// Ligne ajoutée aux textes copiés, partagés ou exportés.
const signatureApplication = '$nomApplication — $mentionCopyright';

/// Appel téléphonique vers l'auteur (lien « tel: », sans espaces).
final lienTelephoneAuteur = Uri(scheme: 'tel', path: telephoneAuteur.replaceAll(' ', ''));
