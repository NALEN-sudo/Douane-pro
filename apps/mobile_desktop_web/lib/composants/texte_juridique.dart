import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'texte_surligne.dart';

/// Paragraphe d'un article : classe (« bl » puce, « it » retrait) et segments
/// de texte (gras ou non).
class Paragraphe {
  const Paragraphe(this.classe, this.segments);

  final String classe;
  final List<(String, bool)> segments;

  String get texte => segments.map((s) => s.$1).join();
}

final _paragraphe = RegExp(r'<p(?:\s+class="([^"]*)")?\s*>(.*?)</p>', dotAll: true);
final _gras = RegExp(r'</?b>');
final _balise = RegExp(r'<[^>]+>');

String _decoder(String texte) => texte
    .replaceAll(_balise, '')
    .replaceAll('&nbsp;', '\u00A0')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&');

/// Lit le sous-ensemble HTML produit par l'import (« p », « b », classes « bl » et « it »).
List<Paragraphe> analyserHtml(String html) {
  final resultat = <Paragraphe>[];
  final trouves = _paragraphe.allMatches(html).toList();
  final blocs = trouves.isEmpty
      ? <(String?, String)>[(null, html)]
      : <(String?, String)>[for (final m in trouves) (m.group(1), m.group(2)!)];
  for (final (classe, contenu) in blocs) {
    final segments = <(String, bool)>[];
    var gras = false;
    var position = 0;
    for (final m in _gras.allMatches(contenu)) {
      if (m.start > position) {
        segments.add((_decoder(contenu.substring(position, m.start)), gras));
      }
      gras = m.group(0) == '<b>';
      position = m.end;
    }
    if (position < contenu.length) {
      segments.add((_decoder(contenu.substring(position)), gras));
    }
    final utiles = segments.where((s) => s.$1.isNotEmpty).toList();
    if (utiles.isNotEmpty) {
      resultat.add(Paragraphe(classe ?? '', utiles));
    }
  }
  return resultat;
}

final _mention = RegExp(
  r'\b[Aa]rt(?:icles?|\.)\s+((?:\d+(?:\s?[-–]\s?\d+)?(?:\s(?:bis|ter|quater))?)'
  r'(?:\s*(?:,|et|à|ou)\s*\d+(?:\s?[-–]\s?\d+)?(?:\s(?:bis|ter|quater))?)*)',
);
final _numero = RegExp(r'\d+(?:\s?[-–]\s?\d+)?(?:\s(?:bis|ter|quater))?');

/// Liens vers d'autres articles repérés dans un texte : (début, fin, numéro visé).
List<(int, int, String)> reperesRenvois(String texte, Map<String, String> renvois) {
  if (renvois.isEmpty) return const [];
  final liens = <(int, int, String)>[];
  for (final m in _mention.allMatches(texte)) {
    final groupe = m.group(1)!;
    // Le groupe 1 termine la correspondance : son début s'en déduit.
    final decalage = m.end - groupe.length;
    for (final n in _numero.allMatches(groupe)) {
      final brut = n.group(0)!.replaceAll('–', '-').replaceAll(' - ', '-');
      final cible = renvois[brut] ?? renvois[brut.replaceAll(' ', '')];
      if (cible != null) {
        liens.add((decalage + n.start, decalage + n.end, cible));
      }
    }
  }
  return liens;
}

/// Texte d'un article, mis en page pour la lecture : caractères à empattement,
/// puces et retraits, renvois cliquables, termes recherchés surlignés.
class TexteJuridique extends StatefulWidget {
  const TexteJuridique({
    super.key,
    required this.html,
    this.renvois = const {},
    this.termes = const [],
    this.surRenvoi,
  });

  final String html;

  /// Texte d'un renvoi (« 139-5 », « 30 ») → numéro de l'article visé.
  final Map<String, String> renvois;
  final List<String> termes;
  final void Function(String numero)? surRenvoi;

  @override
  State<TexteJuridique> createState() => _EtatTexteJuridique();
}

class _EtatTexteJuridique extends State<TexteJuridique> {
  late List<Paragraphe> _paragraphes;
  final Map<String, TapGestureRecognizer> _gestes = {};

  @override
  void initState() {
    super.initState();
    _paragraphes = analyserHtml(widget.html);
  }

  @override
  void didUpdateWidget(TexteJuridique ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.html != widget.html) {
      _paragraphes = analyserHtml(widget.html);
    }
    if (ancien.html != widget.html || ancien.renvois != widget.renvois) {
      _liberer();
    }
  }

  @override
  void dispose() {
    _liberer();
    super.dispose();
  }

  void _liberer() {
    for (final g in _gestes.values) {
      g.dispose();
    }
    _gestes.clear();
  }

  TapGestureRecognizer _geste(String numero) => _gestes.putIfAbsent(
        numero,
        () => TapGestureRecognizer()..onTap = () => widget.surRenvoi?.call(numero),
      );

  List<InlineSpan> _segments(String texte, TextStyle? style, TextStyle surligne, TextStyle lien) {
    final liens = widget.surRenvoi == null ? const <(int, int, String)>[] : reperesRenvois(texte, widget.renvois);
    if (liens.isEmpty) {
      return segmentsSurlignes(texte, widget.termes, surligne, style: style);
    }
    final segments = <InlineSpan>[];
    var position = 0;
    for (final (debut, fin, numero) in liens) {
      if (debut > position) {
        segments.addAll(segmentsSurlignes(texte.substring(position, debut), widget.termes, surligne, style: style));
      }
      segments.add(TextSpan(
        text: texte.substring(debut, fin),
        style: style == null ? lien : style.merge(lien),
        recognizer: _geste(numero),
        semanticsLabel: 'article ${texte.substring(debut, fin)}',
      ));
      position = fin;
    }
    if (position < texte.length) {
      segments.addAll(segmentsSurlignes(texte.substring(position), widget.termes, surligne, style: style));
    }
    return segments;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.textTheme.bodyLarge!.copyWith(
      fontFamily: Polices.lecture,
      fontSize: 17.5,
      height: 1.62,
    );
    final surligne = styleSurlignage(context);
    final lien = TextStyle(
      color: theme.colorScheme.primary,
      decoration: TextDecoration.underline,
      decorationColor: theme.colorScheme.tertiary,
      decorationThickness: 2,
      fontWeight: FontWeight.w600,
    );
    const gras = TextStyle(fontWeight: FontWeight.w600);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in _paragraphes)
          Padding(
            padding: EdgeInsets.only(
              left: switch (p.classe) {
                'bl' => 18,
                'it' => 24,
                _ => 0,
              },
              bottom: 12,
            ),
            child: Text.rich(
              TextSpan(
                style: base,
                children: [
                  if (p.classe == 'bl') const TextSpan(text: '•\u2002'),
                  for (final (texte, estGras) in p.segments)
                    ..._segments(texte, estGras ? gras : null, surligne, lien),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
