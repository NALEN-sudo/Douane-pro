import 'package:material_ui/material_ui.dart';

import '../outils/texte.dart';
import '../theme/couleurs.dart';

/// Style du surlignage des résultats de recherche.
TextStyle styleSurlignage(BuildContext context) {
  final sombre = Theme.of(context).brightness == Brightness.dark;
  return TextStyle(
    backgroundColor: sombre ? Couleurs.dore.withValues(alpha: 0.35) : Couleurs.dore.withValues(alpha: 0.38),
    fontWeight: FontWeight.w600,
  );
}

/// Découpe un extrait balisé par SQLite (\u0001 … \u0002) en segments surlignés.
List<InlineSpan> segmentsBalises(String extrait, TextStyle surligne) {
  final segments = <InlineSpan>[];
  final tampon = StringBuffer();
  var dedans = false;
  void vider() {
    if (tampon.isEmpty) return;
    segments.add(TextSpan(text: tampon.toString(), style: dedans ? surligne : null));
    tampon.clear();
  }

  for (final unite in extrait.codeUnits) {
    if (unite == 1) {
      vider();
      dedans = true;
    } else if (unite == 2) {
      vider();
      dedans = false;
    } else {
      tampon.writeCharCode(unite);
    }
  }
  vider();
  return segments;
}

/// Découpe un texte en segments, en surlignant les termes recherchés
/// (sans tenir compte des accents ni de la casse).
List<InlineSpan> segmentsSurlignes(String texte, List<String> termes, TextStyle surligne, {TextStyle? style}) {
  final intervalles = occurrences(texte, termes);
  if (intervalles.isEmpty) {
    return [TextSpan(text: texte, style: style)];
  }
  final segments = <InlineSpan>[];
  var position = 0;
  for (final (debut, fin) in intervalles) {
    if (debut > position) {
      segments.add(TextSpan(text: texte.substring(position, debut), style: style));
    }
    segments.add(TextSpan(text: texte.substring(debut, fin), style: style == null ? surligne : style.merge(surligne)));
    position = fin;
  }
  if (position < texte.length) {
    segments.add(TextSpan(text: texte.substring(position), style: style));
  }
  return segments;
}

/// Extrait de recherche avec ses marqueurs de surlignage.
class ExtraitBalise extends StatelessWidget {
  const ExtraitBalise(this.extrait, {super.key, this.maxLignes = 3, this.style});

  final String extrait;
  final int maxLignes;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyMedium!.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
    return Text.rich(
      TextSpan(style: base, children: segmentsBalises(extrait, styleSurlignage(context))),
      maxLines: maxLignes,
      overflow: TextOverflow.ellipsis,
    );
  }
}
