import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../donnees/inscription.dart';
import '../donnees/mise_a_jour.dart';
import '../donnees/mise_a_jour_plateforme.dart' show verificationAutorisee;
import '../donnees/modeles.dart';
import '../donnees/ouverture.dart';
import '../donnees/paquet.dart';
import '../donnees/stockage.dart';
import '../donnees/utilisateur.dart';
import '../outils/application.dart' show canalCompilation;

/// Ouverture du stockage (paquet et base personnelle), une fois au démarrage.
final stockageProvider = FutureProvider<Stockage>(
  (ref) async {
    final stockage = await ouvrirStockage();
    ref.onDispose(stockage.fermer);
    return stockage;
  },
  retry: (tentative, erreur) => null,
);

/// Les fournisseurs suivants ne sont lus qu'une fois le stockage ouvert.
/// Les tests les remplacent directement.
final paquetProvider = Provider<PaquetDonnees>((ref) => ref.watch(stockageProvider).requireValue.paquet);

final baseUtilisateurProvider =
    Provider<BaseUtilisateur>((ref) => ref.watch(stockageProvider).requireValue.utilisateur);

final manifesteProvider = Provider<ManifestePaquet>((ref) => ref.watch(stockageProvider).requireValue.manifeste);

final reglagesInitiauxProvider = Provider<Reglages>((ref) => ref.watch(stockageProvider).requireValue.reglages);

// --- Réglages ----------------------------------------------------------------

class ReglagesNotifier extends Notifier<Reglages> {
  @override
  Reglages build() => ref.watch(reglagesInitiauxProvider);

  BaseUtilisateur get _base => ref.read(baseUtilisateurProvider);

  Future<void> changerTheme(ThemeMode theme) async {
    state = state.copie(theme: theme);
    await _base.ecrireReglage('theme', theme.name);
  }

  Future<void> changerEchelleTexte(double echelle) async {
    final valeur = echelle.clamp(Reglages.echelleMin, Reglages.echelleMax).toDouble();
    state = state.copie(echelleTexte: valeur);
    await _base.ecrireReglage('echelle_texte', valeur.toStringAsFixed(2));
  }

  Future<void> marquerPresentationVue() async {
    state = state.copie(presentationVue: true);
    await _base.ecrireReglage('presentation_vue', '1');
  }

  void marquerInscriptionProposee() => state = state.copie(inscriptionAProposer: false);
}

final reglagesProvider = NotifierProvider<ReglagesNotifier, Reglages>(ReglagesNotifier.new);

// --- Inscription (e-mail facultatif, décompte des installations) --------------

/// Les tests remplacent le formulaire et l'envoi.
final formulaireInscriptionProvider = Provider<FormulaireInscription>((ref) => formulaireInscription);

final envoiFormulaireProvider = Provider<EnvoiFormulaire>((ref) => envoyerFormulaireHttp);

final serviceInscriptionProvider = Provider<ServiceInscription>(
  (ref) => ServiceInscription(
    base: ref.watch(baseUtilisateurProvider),
    formulaire: ref.watch(formulaireInscriptionProvider),
    envoyer: ref.watch(envoiFormulaireProvider),
  ),
);

// --- Mise à jour depuis l'application -------------------------------------------

final serviceMiseAJourProvider = Provider<ServiceMiseAJour>((ref) => ServiceMiseAJour());

/// Canal de distribution de cette compilation (`github` ou `play`).
final canalDistributionProvider = Provider<String>((ref) => canalCompilation);

/// Version Google Play : les mises à jour passent par Google Play (règle du
/// magasin) ; ni bandeau, ni téléchargement d'APK.
final versionGooglePlayProvider = Provider<bool>((ref) => ref.watch(canalDistributionProvider) == 'play');

/// Vérification automatique au lancement : jamais dans le navigateur (toujours
/// à jour) ni pendant les tests.
final verificationAutomatiqueProvider = Provider<bool>((ref) => verificationAutorisee);

/// Nouvelle version publiée, vérifiée une fois par lancement ; null si aucune
/// ou si la vérification est impossible (hors connexion).
final miseAJourDisponibleProvider = FutureProvider<VersionPubliee?>(
  (ref) async {
    if (ref.watch(versionGooglePlayProvider)) return null;
    if (!ref.watch(verificationAutomatiqueProvider)) return null;
    try {
      return await ref.watch(serviceMiseAJourProvider).chercher();
    } on EchecMiseAJour {
      return null;
    }
  },
  retry: (tentative, erreur) => null,
);

/// État affiché dans les réglages (relu à chaque ouverture de la page).
final etatInscriptionProvider =
    FutureProvider.autoDispose<EtatInscription>((ref) => ref.watch(serviceInscriptionProvider).etat());

// --- Données personnelles ------------------------------------------------------

final favorisProvider = StreamProvider<List<Favori>>((ref) => ref.watch(baseUtilisateurProvider).surveillerFavoris());

final estFavoriProvider = StreamProvider.autoDispose.family<bool, (String, String)>(
  (ref, cle) => ref.watch(baseUtilisateurProvider).surveillerEstFavori(cle.$1, cle.$2),
);

final notesProvider = StreamProvider<List<Note>>((ref) => ref.watch(baseUtilisateurProvider).surveillerNotes());

final noteProvider = StreamProvider.autoDispose.family<Note?, (String, String)>(
  (ref, cle) => ref.watch(baseUtilisateurProvider).surveillerNote(cle.$1, cle.$2),
);

final historiqueProvider =
    StreamProvider<List<Consultation>>((ref) => ref.watch(baseUtilisateurProvider).surveillerHistorique());

// --- Données du paquet -----------------------------------------------------------

final documentsTextesProvider = Provider<List<DocumentTexte>>((ref) => ref.watch(paquetProvider).documents());

final sommaireProvider = Provider.autoDispose.family<Sommaire?, String>(
  (ref, code) => ref.watch(paquetProvider).sommaire(code),
);

final articleProvider = Provider.autoDispose.family<ArticleComplet?, (String, String)>(
  (ref, cle) => ref.watch(paquetProvider).article(cle.$1, cle.$2),
);

final sectionsTarifProvider = Provider<List<SectionTarif>>((ref) => ref.watch(paquetProvider).sections());

final lignesChapitreProvider = Provider.autoDispose.family<List<LigneTarif>, int>(
  (ref, numero) => ref.watch(paquetProvider).lignesDuChapitre(numero),
);

final termesProvider = Provider<List<Terme>>((ref) => ref.watch(paquetProvider).termes());

final bibliothequeProvider = Provider<List<DocBiblio>>((ref) => ref.watch(paquetProvider).documentsBibliotheque());

/// Recherche : (saisie, catégorie, code du texte auquel la limiter ou null).
final rechercheProvider = Provider.autoDispose.family<ResultatsRecherche, (String, Categorie, String?)>(
  (ref, cle) => ref.watch(paquetProvider).rechercher(cle.$1, filtre: cle.$2, texte: cle.$3),
);

final recherchesRecentesProvider =
    StreamProvider<List<RechercheRecente>>((ref) => ref.watch(baseUtilisateurProvider).surveillerRecherches());

// --- Calculateur ---------------------------------------------------------------

final simulationsProvider =
    StreamProvider<List<SimulationEnregistree>>((ref) => ref.watch(baseUtilisateurProvider).surveillerSimulations());
