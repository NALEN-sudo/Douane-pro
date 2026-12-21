import 'package:material_ui/material_ui.dart';

import '../composants/filet_national.dart';
import '../composants/marque.dart';
import '../outils/application.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';

/// Écran de démarrage : affiché pendant l'ouverture des données hors connexion
/// (la première fois, le paquet est copié dans le dossier de l'application).
class EcranDemarrage extends StatelessWidget {
  const EcranDemarrage({super.key, this.erreur, this.reessayer});

  final Object? erreur;
  final VoidCallback? reessayer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clair = theme.textTheme.bodyMedium!.copyWith(color: Couleurs.blanc.withValues(alpha: 0.82));
    return Scaffold(
      backgroundColor: Couleurs.vertInstitutionnel,
      body: SafeArea(
        child: Column(
          children: [
            const FiletNational(),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DrapeauGuinee(largeur: 48, contour: Couleurs.blanc.withValues(alpha: 0.5)),
                        const SizedBox(height: 20),
                        Text(
                          'Douane\nGuinée Pro',
                          style: theme.textTheme.displaySmall!.copyWith(color: Couleurs.blanc, height: 1.05),
                        ),
                        const SizedBox(height: 14),
                        Container(width: 56, height: 2, color: Couleurs.dore),
                        const SizedBox(height: 14),
                        Text(
                          'Textes douaniers, tarif et références de la République de Guinée.',
                          style: clair,
                        ),
                        const SizedBox(height: 40),
                        if (erreur == null) ...[
                          const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: Couleurs.dore),
                          ),
                          const SizedBox(height: 14),
                          Text('Ouverture des données hors connexion…', style: clair),
                        ] else ...[
                          Text(
                            'Les données hors connexion n\'ont pas pu être ouvertes.',
                            style: theme.textTheme.titleMedium!.copyWith(color: Couleurs.blanc),
                          ),
                          const SizedBox(height: 8),
                          Text('$erreur', style: clair.copyWith(fontFamily: Polices.interface, fontSize: 13)),
                          const SizedBox(height: 20),
                          if (reessayer != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Couleurs.dore,
                                foregroundColor: Couleurs.encre,
                              ),
                              onPressed: reessayer,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Réessayer'),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
              child: Text(
                'Application non officielle. Seule la version publiée au Journal officiel fait foi.\n'
                '$mentionDroits',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall!.copyWith(color: Couleurs.blanc.withValues(alpha: 0.7)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
