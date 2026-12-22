import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../donnees/mise_a_jour.dart';
import '../donnees/mise_a_jour_plateforme.dart';
import '../etat/fournisseurs.dart';
import '../outils/application.dart';
import '../outils/texte.dart';
import '../theme/couleurs.dart';

String _megaoctets(int octets) => '${(octets / 1048576).toStringAsFixed(1).replaceAll('.', ',')} Mo';

/// Bandeau du tableau de bord quand une nouvelle version est publiée.
class BandeauMiseAJour extends ConsumerWidget {
  const BandeauMiseAJour({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(miseAJourDisponibleProvider).value;
    if (version == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final sombre = theme.brightness == Brightness.dark;
    final encre = sombre ? Couleurs.vertLumineux : Couleurs.vertSecondaire;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Material(
        color: sombre ? Couleurs.vertSombre : Couleurs.vertPale,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.system_update_outlined, color: encre),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nouvelle version ${version.version} disponible',
                      style: theme.textTheme.titleSmall!.copyWith(color: encre),
                    ),
                    Text('Vous avez la version $versionApplication.', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () => ouvrirMiseAJour(context, version),
                      child: const Text('Mettre à jour'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Feuille de mise à jour : nouveautés, téléchargement vérifié, installateur.
Future<void> ouvrirMiseAJour(BuildContext context, VersionPubliee version) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => FeuilleMiseAJour(version: version),
    );

class FeuilleMiseAJour extends ConsumerStatefulWidget {
  const FeuilleMiseAJour({super.key, required this.version});

  final VersionPubliee version;

  @override
  ConsumerState<FeuilleMiseAJour> createState() => _EtatFeuilleMiseAJour();
}

class _EtatFeuilleMiseAJour extends ConsumerState<FeuilleMiseAJour> {
  double? _progression;
  String? _erreur;
  var _installateurOuvert = false;

  Future<void> _installer(FichierApk apk) async {
    setState(() {
      _progression = 0;
      _erreur = null;
    });
    try {
      final chemin = await ref.read(serviceMiseAJourProvider).telecharger(
            widget.version,
            apk,
            dossier: await dossierTelechargement(),
            progression: (recus, total) {
              if (mounted) setState(() => _progression = total > 0 ? recus / total : null);
            },
          );
      final echec = await ouvrirInstallateur(chemin);
      if (!mounted) return;
      setState(() {
        _progression = null;
        _installateurOuvert = echec == null;
        _erreur = echec == null ? null : 'L\'installateur ne s\'est pas ouvert ($echec).';
      });
    } on EchecMiseAJour catch (e) {
      if (mounted) {
        setState(() {
          _progression = null;
          _erreur = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = widget.version;
    final apk = estAndroid ? v.apkPour(architectureAppareil) : null;
    final enCours = _progression != null;
    final page = pagePublication(v.version);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Version ${v.version}', style: theme.textTheme.headlineSmall),
            Text(
              [
                if (v.date.isNotEmpty) 'Publiée le ${formatDateIso(v.date)}',
                'vous avez la version $versionApplication',
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            if (v.notes.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Nouveautés', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(v.notes, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 20),
            if (apk != null) ...[
              if (enCours) ...[
                LinearProgressIndicator(value: _progression),
                const SizedBox(height: 8),
                Text(
                  _progression == null
                      ? 'Téléchargement…'
                      : 'Téléchargement : ${(_progression! * 100).floor()} % de ${_megaoctets(apk.taille)}',
                  style: theme.textTheme.bodySmall,
                ),
              ] else
                FilledButton.icon(
                  onPressed: () => _installer(apk),
                  icon: const Icon(Icons.download_outlined),
                  label: Text('Télécharger et installer (${_megaoctets(apk.taille)})'),
                ),
              const SizedBox(height: 12),
              Text(
                _installateurOuvert
                    ? 'Confirmez l\'installation dans la fenêtre d\'Android. Vos favoris, notes et simulations sont '
                        'conservés.'
                    : 'Android vous demandera de confirmer l\'installation. La première fois, autorisez '
                        '$nomApplication à installer des applications, puis revenez appuyer sur « Installer ».',
                style: theme.textTheme.bodySmall,
              ),
            ] else
              FilledButton.icon(
                onPressed: () => launchUrl(page, mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Ouvrir la page de téléchargement'),
              ),
            if (_erreur != null) ...[
              const SizedBox(height: 12),
              Text(_erreur!, style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.error)),
              TextButton(
                onPressed: () => launchUrl(page, mode: LaunchMode.externalApplication),
                child: const Text('Télécharger depuis le navigateur'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Vérification à la demande (réglages).
Future<void> rechercherMiseAJour(BuildContext context, WidgetRef ref) async {
  final messager = ScaffoldMessenger.of(context);
  messager.showSnackBar(const SnackBar(content: Text('Recherche d\'une nouvelle version…')));
  try {
    final version = await ref.read(serviceMiseAJourProvider).chercher();
    messager.hideCurrentSnackBar();
    if (!context.mounted) return;
    if (version == null) {
      messager.showSnackBar(SnackBar(content: Text('Vous avez la dernière version ($versionApplication).')));
    } else {
      await ouvrirMiseAJour(context, version);
    }
  } on EchecMiseAJour catch (e) {
    messager.hideCurrentSnackBar();
    messager.showSnackBar(SnackBar(content: Text(e.message)));
  }
}
