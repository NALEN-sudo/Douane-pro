import 'package:material_ui/material_ui.dart';

/// Indicateur de chargement avec message.
class VueChargement extends StatelessWidget {
  const VueChargement({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5)),
            if (message != null) ...[
              const SizedBox(height: 16),
              Text(message!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}

/// Message d'absence ou d'erreur, avec une action facultative.
class VueMessage extends StatelessWidget {
  const VueMessage({
    super.key,
    required this.icone,
    required this.titre,
    this.message,
    this.action,
    this.erreur = false,
  });

  final IconData icone;
  final String titre;
  final String? message;
  final Widget? action;
  final bool erreur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 40, color: erreur ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(titre, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Élément introuvable dans le paquet (lien périmé, saisie erronée).
class VueIntrouvable extends StatelessWidget {
  const VueIntrouvable({super.key, required this.quoi});

  final String quoi;

  @override
  Widget build(BuildContext context) => VueMessage(
        icone: Icons.search_off,
        titre: '$quoi introuvable',
        message: 'Cet élément ne figure pas dans les données hors connexion installées.',
      );
}

/// Contenu centré et limité en largeur, pour une lecture confortable sur grand écran.
class Colonne extends StatelessWidget {
  const Colonne({super.key, required this.child, this.largeur = 760});

  final Widget child;
  final double largeur;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: largeur), child: child),
      );
}

/// Titre de rubrique dans une page.
class TitreRubrique extends StatelessWidget {
  const TitreRubrique(this.texte, {super.key, this.action, this.marge = const EdgeInsets.fromLTRB(0, 24, 0, 10)});

  final String texte;
  final Widget? action;
  final EdgeInsets marge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: marge,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(texte, style: Theme.of(context).textTheme.titleLarge),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
