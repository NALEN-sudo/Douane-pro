import 'dart:async';

import 'package:flutter/services.dart' show AutofillHints;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../composants/etats.dart';
import '../composants/filet_national.dart';
import '../composants/liens_utilisateur.dart';
import '../composants/marque.dart';
import '../donnees/inscription.dart';
import '../etat/fournisseurs.dart';
import '../outils/application.dart';

/// Inscription facultative, proposée une fois au premier lancement (et depuis
/// les réglages) : l'adresse e-mail permet à l'auteur de connaître le nombre
/// d'utilisateurs. « Plus tard » compte l'installation sans adresse.
class EcranInscription extends ConsumerStatefulWidget {
  const EcranInscription({super.key, this.depuisReglages = false});

  final bool depuisReglages;

  @override
  ConsumerState<EcranInscription> createState() => _EtatInscription();
}

class _EtatInscription extends ConsumerState<EcranInscription> {
  final _email = TextEditingController();
  String? _erreur;
  var _enCours = false;
  EtatInscription? _actuel;

  @override
  void initState() {
    super.initState();
    if (widget.depuisReglages) {
      ref.read(serviceInscriptionProvider).etat().then((e) {
        if (!mounted) return;
        _actuel = e;
        if (e.email != null && _email.text.isEmpty) _email.text = e.email!;
      });
    }
  }

  void _fermer() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/reglages');
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _terminer({String? email}) async {
    setState(() => _enCours = true);
    final service = ref.read(serviceInscriptionProvider);
    final conteneur = ProviderScope.containerOf(context, listen: false);
    await service.memoriser(email: email);
    // envoi sans faire attendre : repris au prochain lancement s'il échoue ;
    // l'état affiché dans les réglages est relu une fois l'envoi terminé
    unawaited(service.envoyerSiNecessaire().catchError((Object _) => false).then((_) {
      try {
        conteneur.invalidate(etatInscriptionProvider);
      } catch (_) {
        // application fermée entre-temps
      }
    }));
    if (!mounted) return;
    ref.read(reglagesProvider.notifier).marquerInscriptionProposee();
    ref.invalidate(etatInscriptionProvider);
    if (email != null) afficherMessage(context, 'Merci ! Votre inscription est enregistrée.');
    widget.depuisReglages ? _fermer() : context.go('/');
  }

  void _valider() {
    final email = normaliserEmail(_email.text);
    if (email == null) {
      setState(() => _erreur = 'Adresse e-mail invalide (exemple : nom@domaine.com)');
      return;
    }
    // même adresse, déjà envoyée : rien à renvoyer
    if (_actuel != null && _actuel!.envoyee && _actuel!.email == email) {
      afficherMessage(context, 'Cette adresse est déjà enregistrée.');
      _fermer();
      return;
    }
    _terminer(email: email);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final discret = theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FiletNational(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                children: [
                  Colonne(
                    largeur: 560,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const DrapeauGuinee(largeur: 48),
                          const SizedBox(height: 24),
                          Text('Bienvenue sur $nomApplication', style: theme.textTheme.headlineMedium),
                          const SizedBox(height: 12),
                          Text(
                            'Laissez votre adresse e-mail : elle permet de savoir combien de personnes utilisent '
                            'l\'application et de vous annoncer les nouvelles versions.',
                            style: theme.textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 24),
                          TextField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            textInputAction: TextInputAction.done,
                            enabled: !_enCours,
                            decoration: InputDecoration(
                              labelText: 'Adresse e-mail',
                              hintText: 'nom@domaine.com',
                              prefixIcon: const Icon(Icons.alternate_email),
                              errorText: _erreur,
                            ),
                            onChanged: (_) {
                              if (_erreur != null) setState(() => _erreur = null);
                            },
                            onSubmitted: (_) => _valider(),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _enCours ? null : _valider,
                              child: const Text('Valider'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton(
                              // depuis les réglages, « Annuler » ne change rien
                              onPressed: _enCours ? null : (widget.depuisReglages ? _fermer : () => _terminer()),
                              child: Text(widget.depuisReglages ? 'Annuler' : 'Plus tard'),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Votre adresse est transmise à $auteurApplication, auteur de l\'application, par un '
                            'formulaire Google. Elle sert uniquement à compter les utilisateurs et à annoncer les '
                            'mises à jour ; elle n\'est ni vendue ni partagée. Même sans adresse, l\'application '
                            'signale une fois son installation (identifiant tiré au hasard, version, système) pour le '
                            'décompte. Hors connexion, l\'envoi est fait plus tard, automatiquement. Pour faire '
                            'supprimer votre adresse : $telephoneAuteur.',
                            style: discret,
                          ),
                          const SizedBox(height: 4),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: () => launchUrl(
                                Uri.parse(lienPolitiqueConfidentialite),
                                mode: LaunchMode.externalApplication,
                              ),
                              icon: const Icon(Icons.privacy_tip_outlined),
                              label: const Text('Politique de confidentialité'),
                            ),
                          ),
                        ],
                      ),
                    ),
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
