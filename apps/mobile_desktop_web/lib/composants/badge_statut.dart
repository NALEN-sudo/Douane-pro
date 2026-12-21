import 'package:material_ui/material_ui.dart';

import '../theme/couleurs.dart';

/// Statut de validation d'une donnée réglementaire (Importé, À vérifier, …).
class BadgeStatut extends StatelessWidget {
  const BadgeStatut({super.key, required this.statut, required this.libelle});

  final String statut;
  final String libelle;

  /// Libellé d'un statut lorsque la donnée n'en fournit pas.
  static String libelleDe(String statut) => switch (statut) {
        'brouillon' => 'Brouillon',
        'importe' => 'Importé',
        'a_verifier' => 'À vérifier',
        'valide' => 'Validé',
        'publie' => 'Publié',
        'abroge' => 'Abrogé',
        'archive' => 'Archivé',
        _ => statut,
      };

  static String explication(String statut) => switch (statut) {
        'importe' =>
          'Extrait automatiquement du document source, sans relecture par un expert habilité.',
        'a_verifier' =>
          'Donnée incertaine : à confirmer contre le texte officiel publié avant tout usage.',
        'valide' => 'Contrôlé par un expert réglementaire.',
        'publie' => 'Validé et publié dans l\'application.',
        'abroge' => 'Texte abrogé, conservé pour mémoire.',
        'archive' => 'Version archivée.',
        _ => 'Statut de la donnée.',
      };

  @override
  Widget build(BuildContext context) {
    final sombre = Theme.of(context).brightness == Brightness.dark;
    final (Color fond, Color texte, IconData icone) = switch (statut) {
      'a_verifier' => sombre
          ? (const Color(0xFF3A3118), const Color(0xFFF1E2B0), Icons.error_outline)
          : (Couleurs.dorePale, Couleurs.doreProfond, Icons.error_outline),
      'importe' => sombre
          ? (const Color(0xFF16304F), Couleurs.bleuLumineux, Icons.download_done)
          : (Couleurs.bleuPale, Couleurs.bleuInformatif, Icons.download_done),
      'valide' || 'publie' => sombre
          ? (Couleurs.vertSombre, Couleurs.vertLumineux, Icons.verified_outlined)
          : (Couleurs.vertPale, Couleurs.vertSecondaire, Icons.verified_outlined),
      'abroge' => sombre
          ? (const Color(0xFF3B1D1D), Couleurs.rougeLumineux, Icons.block)
          : (Couleurs.rougePale, Couleurs.rougeAlerte, Icons.block),
      _ => sombre
          ? (Couleurs.surfaceSombreHaute, Couleurs.texteSombreDoux, Icons.label_outline)
          : (const Color(0xFFEDF1F3), Couleurs.encreDouce, Icons.label_outline),
    };
    return Tooltip(
      message: explication(statut),
      child: Semantics(
        label: 'Statut : $libelle',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 2, 8, 3),
          decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(4)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 14, color: texte),
              const SizedBox(width: 4),
              Text(
                libelle,
                style: Theme.of(context).textTheme.labelMedium!.copyWith(color: texte, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
