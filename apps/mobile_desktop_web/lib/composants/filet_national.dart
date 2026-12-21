import 'package:material_ui/material_ui.dart';

import '../theme/couleurs.dart';

/// Filet aux couleurs nationales (rouge, jaune, vert), en bordure des en-têtes
/// et des pieds de page ; voir aussi [DrapeauGuinee] (composants/marque.dart).
class FiletNational extends StatelessWidget {
  const FiletNational({super.key, this.hauteur = 3});

  final double hauteur;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: hauteur,
        // étirées sur toute la hauteur : une ColoredBox sans enfant n'a sinon
        // aucune hauteur et le filet restait invisible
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
