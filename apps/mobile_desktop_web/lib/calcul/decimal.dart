/// Nombre décimal exact pour les montants (décision D-012) : jamais de flottant
/// binaire. Valeur = [valeur] / 10^[echelle]. Seules l'addition, la
/// multiplication, le décalage de la virgule et l'arrondi à l'entier inférieur
/// sont nécessaires au calcul des droits et taxes : tous sont exacts.
///
/// L'écriture canonique ([toString]) est celle du serveur (`fmt` en Python) :
/// pas d'exposant, pas de zéros inutiles (« 1234.5 », « 100 », « 0 »).
class Decimal implements Comparable<Decimal> {
  Decimal._(BigInt valeur, int echelle)
      : valeur = _normaliser(valeur, echelle).$1,
        echelle = _normaliser(valeur, echelle).$2;

  final BigInt valeur;
  final int echelle;

  static final zero = Decimal._(BigInt.zero, 0);
  static final un = Decimal._(BigInt.one, 0);

  factory Decimal.entier(int n) => Decimal._(BigInt.from(n), 0);

  static (BigInt, int) _normaliser(BigInt v, int e) {
    if (v == BigInt.zero) return (BigInt.zero, 0);
    final dix = BigInt.from(10);
    while (e > 0 && v.remainder(dix) == BigInt.zero) {
      v = v ~/ dix;
      e--;
    }
    return (v, e);
  }

  static final _motif = RegExp(r'^\+?(\d+)(?:\.(\d+))?$');

  /// Lit un montant saisi : espaces (y compris insécables) ignorés, virgule ou
  /// point décimal. Renvoie null si le texte n'est pas un nombre positif.
  static Decimal? essayer(String? texte) {
    if (texte == null) return null;
    final t = texte.replaceAll(RegExp(r'[\s\u00a0\u202f]'), '').replaceAll(',', '.');
    final m = _motif.firstMatch(t);
    if (m == null) return null;
    final fraction = m.group(2) ?? '';
    return Decimal._(BigInt.parse('${m.group(1)}$fraction'), fraction.length);
  }

  static Decimal lire(String texte) {
    final d = essayer(texte);
    if (d == null) throw FormatException('Nombre invalide : « $texte »');
    return d;
  }

  static BigInt _p10(int n) => BigInt.from(10).pow(n);

  Decimal operator +(Decimal o) {
    final e = echelle > o.echelle ? echelle : o.echelle;
    return Decimal._(valeur * _p10(e - echelle) + o.valeur * _p10(e - o.echelle), e);
  }

  Decimal operator -(Decimal o) {
    final e = echelle > o.echelle ? echelle : o.echelle;
    return Decimal._(valeur * _p10(e - echelle) - o.valeur * _p10(e - o.echelle), e);
  }

  Decimal operator *(Decimal o) => Decimal._(valeur * o.valeur, echelle + o.echelle);

  /// Division exacte par 10^n (pourcentage : n = 2 ; kilogrammes en tonnes : n = 3).
  Decimal decaler(int n) => Decimal._(valeur, echelle + n);

  /// Arrondi à l'entier inférieur (Code des douanes, art. 154 : « au franc inférieur »).
  Decimal plancher() {
    if (echelle == 0) return this;
    final d = _p10(echelle);
    var q = valeur ~/ d; // troncature vers zéro
    if (valeur.isNegative && valeur.remainder(d) != BigInt.zero) q -= BigInt.one;
    return Decimal._(q, 0);
  }

  bool get estNegatif => valeur.isNegative;
  bool get estZero => valeur == BigInt.zero;
  bool get estEntier => echelle == 0;

  @override
  int compareTo(Decimal o) => (this - o).valeur.sign;

  bool operator <(Decimal o) => compareTo(o) < 0;
  bool operator >(Decimal o) => compareTo(o) > 0;
  bool operator <=(Decimal o) => compareTo(o) <= 0;
  bool operator >=(Decimal o) => compareTo(o) >= 0;

  @override
  bool operator ==(Object other) => other is Decimal && other.valeur == valeur && other.echelle == echelle;

  @override
  int get hashCode => Object.hash(valeur, echelle);

  @override
  String toString() {
    if (echelle == 0) return valeur.toString();
    final negatif = valeur.isNegative;
    final chiffres = valeur.abs().toString().padLeft(echelle + 1, '0');
    final entier = chiffres.substring(0, chiffres.length - echelle);
    final fraction = chiffres.substring(chiffres.length - echelle);
    return '${negatif ? '-' : ''}$entier.$fraction';
  }
}
