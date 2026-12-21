import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../donnees/utilisateur.dart';
import '../etat/fournisseurs.dart';
import '../routes.dart';

/// Chemin de la page d'un élément de favori, de note ou d'historique.
String? cheminElement(String nature, String reference) {
  if (nature == Nature.article) {
    final i = reference.indexOf('/');
    return i < 0 ? null : Chemins.article(reference.substring(0, i), reference.substring(i + 1));
  }
  if (nature == Nature.tarif) return Chemins.ficheTarif(reference);
  if (nature == Nature.document) return Chemins.documentBibliotheque(reference);
  if (nature == Nature.page) {
    final i = reference.lastIndexOf('/');
    final page = i < 0 ? null : int.tryParse(reference.substring(i + 1));
    return page == null ? null : Chemins.pageBibliotheque(reference.substring(0, i), page);
  }
  return null;
}

IconData iconeNature(String nature) => switch (nature) {
      Nature.article => Icons.article_outlined,
      Nature.tarif => Icons.inventory_2_outlined,
      Nature.document => Icons.folder_outlined,
      Nature.page => Icons.description_outlined,
      _ => Icons.bookmark_border,
    };

/// Ligne de liste vers un élément consulté, mis en favori ou annoté.
class TuileElementUtilisateur extends StatelessWidget {
  const TuileElementUtilisateur({
    super.key,
    required this.nature,
    required this.reference,
    required this.titre,
    this.sousTitre,
    this.suffixe,
  });

  final String nature;
  final String reference;
  final String titre;
  final String? sousTitre;
  final Widget? suffixe;

  @override
  Widget build(BuildContext context) {
    final chemin = cheminElement(nature, reference);
    return ListTile(
      leading: Icon(iconeNature(nature)),
      title: Text(titre, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: sousTitre == null ? null : Text(sousTitre!, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: suffixe,
      enabled: chemin != null,
      onTap: chemin == null ? null : () => context.push(chemin),
    );
  }
}

/// Bouton signet : ajoute ou retire l'élément des favoris.
class BoutonFavori extends ConsumerWidget {
  const BoutonFavori({
    super.key,
    required this.nature,
    required this.reference,
    required this.titre,
    this.sousTitre,
  });

  final String nature;
  final String reference;
  final String titre;
  final String? sousTitre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favori = ref.watch(estFavoriProvider((nature, reference))).value ?? false;
    return IconButton(
      tooltip: favori ? 'Retirer des favoris' : 'Ajouter aux favoris',
      isSelected: favori,
      icon: const Icon(Icons.bookmark_border),
      selectedIcon: Icon(Icons.bookmark, color: Theme.of(context).colorScheme.tertiary),
      onPressed: () async {
        final ajoute = await ref.read(baseUtilisateurProvider).basculerFavori(
              nature: nature,
              reference: reference,
              titre: titre,
              sousTitre: sousTitre,
            );
        if (context.mounted) {
          afficherMessage(context, ajoute ? 'Ajouté aux favoris' : 'Retiré des favoris');
        }
      },
    );
  }
}

/// Bloc « Note personnelle » d'un élément, avec édition.
class BlocNote extends ConsumerWidget {
  const BlocNote({super.key, required this.nature, required this.reference, required this.titre});

  final String nature;
  final String reference;
  final String titre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = ref.watch(noteProvider((nature, reference))).value;
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.edit_note, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(child: Text('Note personnelle', style: theme.textTheme.titleMedium)),
                TextButton(
                  onPressed: () => modifierNote(context, ref, nature: nature, reference: reference, titre: titre),
                  child: Text(note == null ? 'Ajouter' : 'Modifier'),
                ),
              ],
            ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, right: 8),
                child: SelectableText(note.contenu, style: theme.textTheme.bodyLarge),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 8),
                child: Text(
                  'Vos notes restent sur cet appareil.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Ouvre l'éditeur de note ; une note vidée est supprimée.
Future<void> modifierNote(
  BuildContext context,
  WidgetRef ref, {
  required String nature,
  required String reference,
  required String titre,
}) async {
  final base = ref.read(baseUtilisateurProvider);
  final actuelle = ref.read(noteProvider((nature, reference))).value;
  final resultat = await showDialog<String>(
    context: context,
    builder: (context) => _EditeurNote(titre: titre, contenuInitial: actuelle?.contenu ?? ''),
  );
  if (resultat == null) return;
  await base.enregistrerNote(nature: nature, reference: reference, titre: titre, contenu: resultat);
  if (context.mounted) {
    afficherMessage(context, resultat.trim().isEmpty ? 'Note supprimée' : 'Note enregistrée');
  }
}

/// Boîte de saisie d'une note. Elle possède son contrôleur de texte : il n'est
/// libéré qu'une fois la boîte retirée, animation de fermeture comprise.
class _EditeurNote extends StatefulWidget {
  const _EditeurNote({required this.titre, required this.contenuInitial});

  final String titre;
  final String contenuInitial;

  @override
  State<_EditeurNote> createState() => _EditeurNoteState();
}

class _EditeurNoteState extends State<_EditeurNote> {
  late final TextEditingController _controleur = TextEditingController(text: widget.contenuInitial);

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Note : ${widget.titre}', maxLines: 2, overflow: TextOverflow.ellipsis),
      content: SizedBox(
        width: 520,
        child: TextField(
          controller: _controleur,
          autofocus: true,
          minLines: 5,
          maxLines: 12,
          decoration: const InputDecoration(
            hintText: 'Votre note…',
            border: OutlineInputBorder(),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.of(context).pop(_controleur.text), child: const Text('Enregistrer')),
      ],
    );
  }
}

void afficherMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
}

Future<void> copierTexte(BuildContext context, String texte, {String message = 'Texte copié'}) async {
  await Clipboard.setData(ClipboardData(text: texte));
  if (context.mounted) afficherMessage(context, message);
}

Future<void> partagerTexte(BuildContext context, String texte, {String? sujet}) async {
  final boite = context.findRenderObject() as RenderBox?;
  try {
    await SharePlus.instance.share(ShareParams(
      text: texte,
      subject: sujet,
      sharePositionOrigin: boite == null ? null : boite.localToGlobal(Offset.zero) & boite.size,
    ));
  } catch (_) {
    if (context.mounted) {
      await copierTexte(context, texte, message: 'Partage indisponible : le texte a été copié');
    }
  }
}
