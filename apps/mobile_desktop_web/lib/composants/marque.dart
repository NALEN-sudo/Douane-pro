import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../outils/application.dart';
import '../theme/couleurs.dart';

/// Drapeau de la Guinée : trois bandes verticales égales, rouge, jaune et vert,
/// proportions 3:2. Marque l'identité guinéenne de l'application ; ce n'est ni
/// un emblème officiel ni un sceau de l'administration.
class DrapeauGuinee extends StatelessWidget {
  const DrapeauGuinee({super.key, this.largeur = 36, this.contour});

  final double largeur;

  /// Filet autour du drapeau, utile sur un fond de couleur proche.
  final Color? contour;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: largeur,
        height: largeur * 2 / 3,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(largeur / 18),
          border: contour == null ? null : Border.all(color: contour!),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: ColoredBox(color: Couleurs.drapeauRouge)),
            Expanded(child: ColoredBox(color: Couleurs.drapeauJaune)),
            Expanded(child: ColoredBox(color: Couleurs.drapeauVert)),
          ],
        ),
      ),
    );
  }
}

/// Mention des droits et contact de l'auteur, en pied de page.
class MentionAuteur extends StatelessWidget {
  const MentionAuteur({super.key, this.centre = false});

  final bool centre;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final discret = theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: centre ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DrapeauGuinee(largeur: 21),
            const SizedBox(width: 8),
            Flexible(child: Text(mentionDroits, style: discret.copyWith(fontWeight: FontWeight.w600))),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          'Conception et réalisation : $auteurApplication',
          style: discret,
          textAlign: centre ? TextAlign.center : TextAlign.start,
        ),
        Tooltip(
          message: 'Appeler $auteurApplication',
          child: TextButton.icon(
            onPressed: () => launchUrl(lienTelephoneAuteur),
            icon: const Icon(Icons.call_outlined, size: 18),
            label: const Text(telephoneAuteur),
          ),
        ),
      ],
    );
  }
}
