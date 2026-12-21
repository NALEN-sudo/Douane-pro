import 'package:material_ui/material_ui.dart';

import '../theme/couleurs.dart';

/// Filet aux couleurs nationales (rouge, jaune, vert), discret : seule
/// présence des couleurs du drapeau dans l'interface.
class FiletNational extends StatelessWidget {
  const FiletNational({super.key, this.hauteur = 3});

  final double hauteur;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: hauteur,
        child: const Row(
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
