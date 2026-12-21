/// Outils de texte : normalisation sans accents, découpage des requêtes,
/// formats d'affichage français. Aucune dépendance à Flutter.
library;

final Map<int, int> _sansAccents = _construireTable();

Map<int, int> _construireTable() {
  final table = <int, int>{};
  void ajouter(String lettres, String base) {
    for (final unite in lettres.codeUnits) {
      table[unite] = base.codeUnitAt(0);
    }
  }

  ajouter('àáâãäå', 'a');
  ajouter('ÀÁÂÃÄÅ', 'A');
  ajouter('æ', 'a');
  ajouter('Æ', 'A');
  ajouter('ç', 'c');
  ajouter('Ç', 'C');
  ajouter('èéêë', 'e');
  ajouter('ÈÉÊË', 'E');
  ajouter('ìíîï', 'i');
  ajouter('ÌÍÎÏ', 'I');
  ajouter('ñ', 'n');
  ajouter('Ñ', 'N');
  ajouter('òóôõö', 'o');
  ajouter('ÒÓÔÕÖ', 'O');
  ajouter('œ', 'o');
  ajouter('Œ', 'O');
  ajouter('ùúûü', 'u');
  ajouter('ÙÚÛÜ', 'U');
  ajouter('ýÿ', 'y');
  ajouter('ÝŸ', 'Y');
  ajouter('’‘ʼ', "'");
  return table;
}

/// Retire les accents et met en minuscules (lettres latines), en conservant
/// exactement la longueur de la chaîne : la position d'un caractère dans le
/// résultat est la même que dans l'original, ce qui permet de surligner.
String normaliser(String texte) {
  final unites = texte.codeUnits;
  final sortie = List<int>.filled(unites.length, 0);
  for (var i = 0; i < unites.length; i++) {
    var u = _sansAccents[unites[i]] ?? unites[i];
    if (u >= 65 && u <= 90) {
      u += 32;
    }
    sortie[i] = u;
  }
  return String.fromCharCodes(sortie);
}

bool estLettreOuChiffre(int unite) =>
    (unite >= 97 && unite <= 122) ||
    (unite >= 65 && unite <= 90) ||
    (unite >= 48 && unite <= 57) ||
    unite > 127 && unite != 0x2019 && unite != 0x00A0 && unite != 0x202F;

const Set<String> _motsVides = {
  'a', 'au', 'aux', 'ce', 'ces', 'd', 'dans', 'de', 'des', 'du', 'en', 'et',
  'l', 'la', 'le', 'les', 'ou', 'par', 'pour', 'qu', 'que', 'qui', 'sa', 'se',
  'ses', 'son', 'sur', 'un', 'une', 'n', 's', 'c', 'j', 'm', 't',
};

final RegExp _mot = RegExp(r'[\p{L}\p{N}]+', unicode: true);

/// Mots significatifs d'une saisie, normalisés (sans accents, minuscules).
/// Les mots vides sont écartés, sauf s'il ne reste rien d'autre.
List<String> termesRecherche(String saisie) {
  final mots = _mot
      .allMatches(normaliser(saisie))
      .map((m) => m.group(0)!)
      .where((m) => m.isNotEmpty)
      .toList();
  final utiles = mots.where((m) => !_motsVides.contains(m)).toList();
  return utiles.isEmpty ? mots : utiles;
}

/// Requête FTS5 sûre : chaque terme entre guillemets, recherché comme préfixe.
/// Renvoie null si la saisie ne contient aucun mot.
String? requeteFts(String saisie) {
  final termes = termesRecherche(saisie);
  if (termes.isEmpty) {
    return null;
  }
  return termes.map((t) => '"${t.replaceAll('"', '')}"*').join(' ');
}

/// Intervalles [début, fin[ des occurrences des termes (au début d'un mot),
/// fusionnés et triés, dans le texte d'origine.
List<(int, int)> occurrences(String texte, List<String> termes) {
  if (termes.isEmpty || texte.isEmpty) {
    return const [];
  }
  final norme = normaliser(texte);
  final trouves = <(int, int)>[];
  for (final terme in termes) {
    if (terme.isEmpty) {
      continue;
    }
    var depart = 0;
    while (true) {
      final i = norme.indexOf(terme, depart);
      if (i < 0) {
        break;
      }
      final debutDeMot = i == 0 || !estLettreOuChiffre(norme.codeUnitAt(i - 1));
      if (debutDeMot) {
        var fin = i + terme.length;
        // le terme est un préfixe : on surligne jusqu'à la fin du mot
        while (fin < norme.length && estLettreOuChiffre(norme.codeUnitAt(fin))) {
          fin++;
        }
        trouves.add((i, fin));
      }
      depart = i + terme.length;
    }
  }
  if (trouves.isEmpty) {
    return const [];
  }
  trouves.sort((a, b) => a.$1.compareTo(b.$1));
  final fusion = <(int, int)>[trouves.first];
  for (final intervalle in trouves.skip(1)) {
    final dernier = fusion.last;
    if (intervalle.$1 <= dernier.$2) {
      if (intervalle.$2 > dernier.$2) {
        fusion[fusion.length - 1] = (dernier.$1, intervalle.$2);
      }
    } else {
      fusion.add(intervalle);
    }
  }
  return fusion;
}

/// Entier avec séparateur de milliers français (espace fine insécable).
String formatEntier(int n) {
  final signe = n < 0 ? '-' : '';
  final chiffres = n.abs().toString();
  final tampon = StringBuffer();
  for (var i = 0; i < chiffres.length; i++) {
    if (i > 0 && (chiffres.length - i) % 3 == 0) {
      tampon.write('\u202F');
    }
    tampon.write(chiffres[i]);
  }
  return '$signe$tampon';
}

/// Montant décimal écrit en texte (« 124784181.375 ») avec séparateurs
/// français, sans passer par un nombre à virgule flottante : « 124 784 181,375 ».
String formatMontant(String? montant) {
  if (montant == null || montant.isEmpty) return '';
  final negatif = montant.startsWith('-');
  final t = negatif ? montant.substring(1) : montant;
  final parties = t.split('.');
  final entier = parties[0];
  final tampon = StringBuffer();
  for (var i = 0; i < entier.length; i++) {
    if (i > 0 && (entier.length - i) % 3 == 0) tampon.write('\u202F');
    tampon.write(entier[i]);
  }
  final fraction = parties.length > 1 ? ',${parties[1]}' : '';
  return '${negatif ? '-' : ''}$tampon$fraction';
}

const List<String> _mois = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
  'septembre', 'octobre', 'novembre', 'décembre',
];

/// « 2015-05-25 » devient « 25 mai 2015 ». Toute autre forme est rendue telle quelle.
String formatDateIso(String? iso) {
  if (iso == null || iso.isEmpty) {
    return '';
  }
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(iso);
  if (m == null) {
    return iso;
  }
  final jour = int.parse(m.group(3)!);
  final mois = int.parse(m.group(2)!);
  if (mois < 1 || mois > 12) {
    return iso;
  }
  return '${jour == 1 ? '1er' : jour} ${_mois[mois - 1]} ${m.group(1)}';
}

/// Date et heure locales courtes : « 21 déc. 2026 à 15 h 05 ».
String formatHorodatage(DateTime moment) {
  final local = moment.toLocal();
  const abreges = [
    'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.',
    'oct.', 'nov.', 'déc.',
  ];
  final minutes = local.minute.toString().padLeft(2, '0');
  return '${local.day} ${abreges[local.month - 1]} ${local.year} à ${local.hour} h $minutes';
}

/// Taux décimal stocké en texte (« 5.0000 ») affiché sans passer par un
/// nombre à virgule flottante : « 5 % », « 0,25 % ».
String formatTauxDecimal(String taux) {
  var t = taux.trim();
  if (t.isEmpty) {
    return t;
  }
  if (t.contains('.')) {
    t = t.replaceFirst(RegExp(r'0+$'), '');
    if (t.endsWith('.')) {
      t = t.substring(0, t.length - 1);
    }
  }
  return '${t.replaceAll('.', ',')}\u202F%';
}

/// Première lettre en majuscule, le reste en minuscules (titres saisis en capitales).
String casPhrase(String texte) {
  final t = texte.trim();
  if (t.isEmpty) {
    return t;
  }
  final minuscules = t.toLowerCase();
  return minuscules[0].toUpperCase() + minuscules.substring(1);
}

/// Normalise un numéro d'article saisi : « 356bis », « art. 356 BIS » → « 356 bis ».
String? normaliserNumeroArticle(String saisie) {
  final m = RegExp(
    r'(\d+)\s*(bis|ter|quater|quinquies)?\b',
    caseSensitive: false,
  ).firstMatch(saisie);
  if (m == null) {
    return null;
  }
  final suffixe = m.group(2);
  return suffixe == null ? m.group(1)! : '${m.group(1)} ${suffixe.toLowerCase()}';
}

/// Chiffres d'un code tarifaire saisi (« 0101.21 » → « 010121 »), ou null si
/// la saisie n'est pas un code.
String? chiffresCode(String saisie) {
  final t = saisie.trim();
  if (!RegExp(r'^\d[\d.\s]*$').hasMatch(t)) {
    return null;
  }
  final chiffres = t.replaceAll(RegExp(r'[^\d]'), '');
  return chiffres.length >= 2 ? chiffres : null;
}

/// Titre saisi entièrement en capitales, remis en casse de phrase seulement
/// s'il porte des capitales accentuées (« DÉFINITIONS » → « Définitions ») :
/// des capitales sans accents (« REGNE VEGETAL ») sont laissées telles
/// quelles, faute de pouvoir rétablir les accents sans les inventer.
String titreLisible(String titre) {
  final t = titre.trim();
  final enCapitales = t.isNotEmpty && t == t.toUpperCase() && t != t.toLowerCase();
  final accentuee = RegExp('[ÀÂÄÇÉÈÊËÎÏÔÖÙÛÜŸŒÆ]').hasMatch(t);
  return enCapitales && accentuee ? casPhrase(t) : t;
}
