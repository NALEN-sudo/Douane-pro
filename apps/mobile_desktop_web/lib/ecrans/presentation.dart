import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/badge_statut.dart';
import '../composants/filet_national.dart';
import '../etat/fournisseurs.dart';
import '../outils/texte.dart';
import '../theme/couleurs.dart';

/// Présentation de l'application, au premier lancement (et depuis les réglages).
class EcranPresentation extends ConsumerStatefulWidget {
  const EcranPresentation({super.key});

  @override
  ConsumerState<EcranPresentation> createState() => _EtatPresentation();
}

class _EtatPresentation extends ConsumerState<EcranPresentation> {
  final _pages = PageController();
  var _indice = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _terminer() async {
    await ref.read(reglagesProvider.notifier).marquerPresentationVue();
    if (!mounted) return;
    final inscription =
        ref.read(reglagesProvider).inscriptionAProposer && ref.read(formulaireInscriptionProvider).configure;
    context.go(inscription ? '/inscription' : '/');
  }

  void _suivant() {
    if (_indice >= 2) {
      _terminer();
    } else {
      _pages.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paquet = ref.watch(paquetProvider);
    final theme = Theme.of(context);
    final documents = ref.watch(documentsTextesProvider);
    final articles = documents.fold<int>(0, (n, d) => n + d.nombreArticles);
    final lignes = paquet.nombreLignesTarifaires();
    final termes = ref.watch(termesProvider).length;
    final bibliotheque = ref.watch(bibliothequeProvider).length;

    final pages = <Widget>[
      _Page(
        icone: Icons.menu_book_outlined,
        titre: 'Les textes douaniers, à portée de main',
        paragraphes: [
          '${formatEntier(articles)} articles du Code des douanes et du Statut du personnel, '
              'classés comme dans les textes, avec renvois entre articles.',
          'Le tarif extérieur commun (SH 2022) : ${formatEntier(lignes)} lignes tarifaires et leurs droits et taxes.',
          'Un dictionnaire de $termes définitions et une bibliothèque de $bibliotheque documents de référence.',
        ],
      ),
      const _Page(
        icone: Icons.cloud_off_outlined,
        titre: 'Tout fonctionne sans connexion',
        paragraphes: [
          'Les données sont installées avec l\'application : consultation, recherche plein texte, favoris, '
              'notes et historique restent disponibles hors réseau.',
          'Vos favoris, notes et historique restent sur cet appareil.',
          'Recherche rapide depuis n\'importe quel écran ; sur ordinateur, Ctrl+K.',
        ],
      ),
      _Page(
        icone: Icons.gavel_outlined,
        titre: 'Une application non officielle',
        paragraphes: const [
          'Douane Guinée Pro n\'est pas un service de l\'État ni de la Direction générale des douanes. '
              'Seule la version publiée au Journal officiel fait foi.',
          'Chaque article et chaque taux indique sa source, sa page d\'origine et son statut :',
        ],
        pied: const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            BadgeStatut(statut: 'importe', libelle: 'Importé'),
            BadgeStatut(statut: 'a_verifier', libelle: 'À vérifier'),
          ],
        ),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const FiletNational(),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: TextButton(onPressed: _terminer, child: const Text('Passer')),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _indice = i),
                children: pages,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Row(
                children: [
                  for (var i = 0; i < pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(right: 6),
                      width: i == _indice ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _indice ? Couleurs.dore : theme.colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _suivant,
                    child: Text(_indice >= 2 ? 'Commencer' : 'Suivant'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.icone, required this.titre, required this.paragraphes, this.pied});

  final IconData icone;
  final String titre;
  final List<String> paragraphes;
  final Widget? pied;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icone, size: 40, color: theme.colorScheme.primary),
              const SizedBox(height: 20),
              Text(titre, style: theme.textTheme.headlineMedium),
              const SizedBox(height: 12),
              Container(width: 48, height: 2, color: Couleurs.dore),
              const SizedBox(height: 20),
              for (final p in paragraphes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(p, style: theme.textTheme.bodyLarge),
                ),
              if (pied != null) ...[const SizedBox(height: 4), pied!],
            ],
          ),
        ),
      ),
    );
  }
}
