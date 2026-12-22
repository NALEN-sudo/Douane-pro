import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../composants/badge_statut.dart';
import '../composants/etats.dart';
import '../composants/filet_national.dart';
import '../composants/marque.dart';
import '../composants/mise_a_jour.dart';
import '../donnees/inscription.dart';
import '../donnees/stockage.dart';
import '../etat/fournisseurs.dart';
import '../outils/application.dart';
import '../outils/sources.dart';
import '../outils/texte.dart';
import '../theme/theme.dart';

/// Réglages : apparence, taille du texte, données, à propos.
class EcranReglages extends ConsumerWidget {
  const EcranReglages({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reglages = ref.watch(reglagesProvider);
    final notificateur = ref.read(reglagesProvider.notifier);
    final manifeste = ref.watch(manifesteProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: barreApplication(context, titre: const Text('Réglages')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Colonne(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TitreRubrique('Apparence'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Thème', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 10),
                        SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(value: ThemeMode.system, label: Text('Système'), icon: Icon(Icons.brightness_auto_outlined)),
                            ButtonSegment(value: ThemeMode.light, label: Text('Clair'), icon: Icon(Icons.light_mode_outlined)),
                            ButtonSegment(value: ThemeMode.dark, label: Text('Sombre'), icon: Icon(Icons.dark_mode_outlined)),
                          ],
                          selected: {reglages.theme},
                          onSelectionChanged: (choix) => notificateur.changerTheme(choix.first),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(child: Text('Taille du texte', style: theme.textTheme.titleMedium)),
                            Text('${(reglages.echelleTexte * 100).round()} %', style: theme.textTheme.bodyMedium),
                          ],
                        ),
                        Slider(
                          value: reglages.echelleTexte,
                          min: Reglages.echelleMin,
                          max: Reglages.echelleMax,
                          divisions: 15,
                          label: '${(reglages.echelleTexte * 100).round()} %',
                          onChanged: (v) => notificateur.changerEchelleTexte(v),
                        ),
                        Text(
                          'Article 1er — Au sens du présent Code, on entend par…',
                          style: theme.textTheme.bodyLarge!.copyWith(fontFamily: Polices.lecture),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: reglages.echelleTexte == 1.0 ? null : () => notificateur.changerEchelleTexte(1.0),
                            child: const Text('Taille normale'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const TitreRubrique('Données hors connexion'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.offline_pin_outlined),
                        title: Text('Version ${manifeste.version}'),
                        subtitle: Text(
                          'Produite le ${formatDateIso(manifeste.creeLe)} · '
                          '${(manifeste.taille / 1048576).toStringAsFixed(1).replaceAll('.', ',')} Mo · '
                          'SHA-256 ${manifeste.empreinte.substring(0, 12)}…',
                        ),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.fact_check_outlined),
                        title: const Text('Sources et statuts des données'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/reglages/a-propos'),
                      ),
                    ],
                  ),
                ),
                const TitreRubrique('Application'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.slideshow_outlined),
                        title: const Text('Revoir la présentation'),
                        onTap: () => context.go('/presentation'),
                      ),
                      if (ref.watch(formulaireInscriptionProvider).configure) ...[
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.alternate_email),
                          title: const Text('Mon inscription'),
                          subtitle: Text(switch (ref.watch(etatInscriptionProvider).value) {
                            null => '…',
                            EtatInscription(email: final email?, envoyee: true) => '$email · envoyée',
                            EtatInscription(email: final email?) => '$email · envoi à la prochaine connexion',
                            _ => 'Aucune adresse : appuyez pour vous inscrire',
                          }),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/inscription?depuis=reglages'),
                        ),
                      ],
                      const Divider(),
                      if (ref.watch(versionGooglePlayProvider))
                        ListTile(
                          leading: const Icon(Icons.system_update_outlined),
                          title: const Text('Mises à jour'),
                          subtitle: Text('Version installée : $versionApplication · par Google Play'),
                          trailing: const Icon(Icons.open_in_new),
                          onTap: () => launchUrl(Uri.parse(lienGooglePlay), mode: LaunchMode.externalApplication),
                        )
                      else
                        ListTile(
                          leading: const Icon(Icons.system_update_outlined),
                          title: const Text('Rechercher une mise à jour'),
                          subtitle: Text('Version installée : $versionApplication'),
                          onTap: () => rechercherMiseAJour(context, ref),
                        ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: const Text('À propos'),
                        subtitle: Text('$nomApplication $versionApplication · application non officielle'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/reglages/a-propos'),
                      ),
                      const Divider(),
                      const ListTile(
                        leading: Icon(Icons.copyright),
                        title: Text(mentionDroits),
                        subtitle: Text('Conception et réalisation : $auteurApplication'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.call_outlined),
                        title: const Text('Contacter l\'auteur'),
                        subtitle: const Text(telephoneAuteur),
                        onTap: () => launchUrl(lienTelephoneAuteur),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.privacy_tip_outlined),
                        title: const Text('Politique de confidentialité'),
                        subtitle: const Text('Données collectées, usage, suppression'),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => launchUrl(Uri.parse(lienPolitiqueConfidentialite), mode: LaunchMode.externalApplication),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.article_outlined),
                        title: const Text('Licences des composants'),
                        onTap: () => showLicensePage(
                          context: context,
                          applicationName: nomApplication,
                          applicationVersion: versionApplication,
                          applicationIcon: const Padding(
                            padding: EdgeInsets.all(12),
                            child: DrapeauGuinee(largeur: 48),
                          ),
                          applicationLegalese: '$mentionDroits\n'
                              'Application non officielle. Les textes officiels reproduits restent régis par leur '
                              'propre statut ; les composants ci-dessous sont soumis à leurs licences.',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// À propos : statut non officiel, sources, statuts de validation, raccourcis.
class EcranAPropos extends ConsumerWidget {
  const EcranAPropos({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final paquet = ref.watch(paquetProvider);
    final documents = ref.watch(documentsTextesProvider);
    final version = paquet.versionTarif();
    final bibliotheque = ref.watch(bibliothequeProvider);
    final paragraphe = theme.textTheme.bodyLarge;

    return Scaffold(
      appBar: barreApplication(context, titre: const Text('À propos')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Colonne(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const DrapeauGuinee(largeur: 36),
                    const SizedBox(width: 12),
                    Expanded(child: Text(nomApplication, style: theme.textTheme.headlineMedium)),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Version $versionApplication · $mentionCopyright', style: theme.textTheme.bodySmall),
                const SizedBox(height: 12),
                const FiletNational(hauteur: 2),
                const SizedBox(height: 16),
                Text(
                  'Application d\'assistance aux professionnels du dédouanement en République de Guinée. '
                  'Ce n\'est pas un service de l\'État ni de la Direction générale des douanes : '
                  'seule la version publiée au Journal officiel fait foi.',
                  style: paragraphe,
                ),
                const TitreRubrique('Statut des données'),
                Text(
                  'Aucune donnée juridique ou fiscale n\'est inventée. Chaque élément indique sa source, '
                  'sa page d\'origine et son statut :',
                  style: paragraphe,
                ),
                const SizedBox(height: 12),
                // pastille au-dessus de son explication : pas de colonne de largeur
                // fixe, qui débordait avec un grand texte
                for (final s in ['importe', 'a_verifier', 'valide'])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BadgeStatut(statut: s, libelle: BadgeStatut.libelleDe(s)),
                        const SizedBox(height: 4),
                        Text(BadgeStatut.explication(s), style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ),
                const TitreRubrique('Sources'),
                for (final d in documents)
                  _Source(titre: d.titre, detail: '${d.reference} · ${d.fichierSource ?? ''}', statut: d.statut, libelle: d.statutLibelle),
                if (version != null)
                  _Source(titre: version.titre, detail: version.notes ?? '', statut: version.statut, libelle: version.statutLibelle),
                _Source(
                  titre: 'Bibliothèque de référence',
                  detail: '${bibliotheque.length} documents publiés (DGD, Journal officiel, OMC), avec leur adresse d\'origine '
                      'et leur empreinte SHA-256. Les publications sous droits réservés ne sont pas reproduites.',
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => launchUrl(Uri.parse('$depotProjet/blob/main/DATA_SOURCES.md'), mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: const Text('Registre complet des sources'),
                  ),
                ),
                const TitreRubrique('Auteur et droits'),
                Text(
                  'Conception, réalisation et droits sur l\'application (code, présentation, organisation des '
                  'données) : $auteurApplication. Les textes officiels reproduits restent régis par leur propre statut ; '
                  'les polices et les composants libres sont soumis à leurs licences.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                const MentionAuteur(),
                const TitreRubrique('Raccourcis clavier'),
                Text(
                  'Ctrl+K ou Ctrl+F : recherche. Alt+← et Alt+→ : article ou page précédent et suivant. '
                  'Tab et Maj+Tab : passer d\'un élément à l\'autre ; Entrée : ouvrir.',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Source extends StatelessWidget {
  const _Source({required this.titre, required this.detail, this.statut, this.libelle});

  final String titre;
  final String detail;
  final String? statut;
  final String? libelle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(titre, style: theme.textTheme.titleSmall),
              if (statut != null) BadgeStatut(statut: statut!, libelle: libelle ?? BadgeStatut.libelleDe(statut!)),
            ],
          ),
          if (detail.isNotEmpty) Text(detail, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
