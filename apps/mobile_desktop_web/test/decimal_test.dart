// Type décimal exact du calculateur : lecture, écriture canonique (identique
// au serveur), opérations et arrondi au franc inférieur.
import 'package:douane_guinee_pro/calcul/decimal.dart';
import 'package:flutter_test/flutter_test.dart';

Decimal d(String s) => Decimal.lire(s);

void main() {
  test('lecture des saisies', () {
    expect(Decimal.essayer('12 500,40').toString(), '12500.4');
    expect(Decimal.essayer('1\u202F000\u00a0000').toString(), '1000000');
    expect(Decimal.essayer('0.50').toString(), '0.5');
    expect(Decimal.essayer('+7').toString(), '7');
    for (final invalide in ['', 'abc', '-5', '1e3', '1.2.3', '.5', null]) {
      expect(Decimal.essayer(invalide), isNull, reason: '$invalide');
    }
  });

  test('écriture canonique (comme fmt côté serveur)', () {
    expect(['1.2300', '100', '100.0', '0.000', '0.5', '007'].map((x) => d(x).toString()), ['1.23', '100', '100', '0', '0.5', '7']);
    expect(Decimal.zero.toString(), '0');
    expect((d('0.1') - d('0.3')).toString(), '-0.2');
  });

  test('opérations exactes', () {
    expect((d('0.1') + d('0.2')).toString(), '0.3'); // pas d'erreur binaire
    expect((d('14425.5') * d('8650.25')).toString(), '124784181.375');
    expect((d('124784181.375') * d('18')).decaler(2).toString(), '22461152.6475');
    expect(d('25400').decaler(3).toString(), '25.4');
    expect(d('2') > d('1.99') && d('1.5') <= d('1.50') && d('3') == d('3.000'), isTrue);
  });

  test('arrondi au franc inférieur (art. 154)', () {
    expect(d('19999.98').plancher().toString(), '19999');
    expect(d('49999.95').plancher().toString(), '49999');
    expect(d('5').plancher().toString(), '5');
    expect(d('0.999').plancher().toString(), '0');
    expect((d('0') - d('0.5')).plancher().toString(), '-1');
  });
}
