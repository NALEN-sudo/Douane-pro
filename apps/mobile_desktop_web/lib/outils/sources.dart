import '../donnees/paquet.dart';

/// Dépôt public du projet, où sont conservés les documents sources fournis
/// (dossier documents/official). Utilisé quand le document n'a pas d'adresse
/// de publication connue.
const depotProjet = 'https://github.com/NALEN-sudo/Douane-pro';

class LienSource {
  const LienSource(this.adresse, this.libelle);

  final Uri adresse;
  final String libelle;
}

/// Lien vers le document d'origine d'un article : l'adresse de publication si
/// le fichier source figure dans la bibliothèque (même empreinte SHA-256),
/// sinon la copie conservée dans le dépôt du projet.
LienSource? lienDocumentOriginal(
  PaquetDonnees paquet, {
  required String? fichier,
  required String? empreinte,
  int? page,
}) {
  final ancre = page == null ? '' : '#page=$page';
  final doc = paquet.documentParEmpreinte(empreinte);
  final url = doc?.urlSource;
  if (url != null && url.isNotEmpty) {
    final estPdf = url.toLowerCase().endsWith('.pdf');
    final adresse = Uri.tryParse(estPdf ? '$url$ancre' : url);
    if (adresse != null) {
      return LienSource(adresse, 'Ouvrir le document publié');
    }
  }
  if (fichier == null || fichier.isEmpty) return null;
  final adresse = Uri.tryParse('$depotProjet/blob/main/documents/official/${Uri.encodeComponent(fichier)}');
  return adresse == null ? null : LienSource(adresse, 'Ouvrir le PDF d\'origine (dépôt du projet)');
}
