import 'package:material_ui/material_ui.dart';

/// Charte graphique du cahier des charges (§7.1), et quelques teintes dérivées.
abstract final class Couleurs {
  // Charte §7.1
  static const vertInstitutionnel = Color(0xFF103D32);
  static const vertSecondaire = Color(0xFF1B5E45);
  static const dore = Color(0xFFD4AF37);
  static const blanc = Color(0xFFFFFFFF);
  static const fondClair = Color(0xFFF5F7F9);
  static const fondSombre = Color(0xFF101820);
  static const rougeAlerte = Color(0xFFC62828);
  static const bleuInformatif = Color(0xFF1565C0);

  // Couleurs nationales, employées avec modération (filet tricolore).
  static const drapeauRouge = Color(0xFFCE1126);
  static const drapeauJaune = Color(0xFFFCD116);
  static const drapeauVert = Color(0xFF009460);

  // Teintes dérivées
  static const encre = Color(0xFF15231E);
  static const encreDouce = Color(0xFF4C5C57);
  static const filet = Color(0xFFDCE3E6);
  static const vertPale = Color(0xFFE3EEE8);
  static const dorePale = Color(0xFFF7EFD2);
  static const doreProfond = Color(0xFF6E5610);
  static const bleuPale = Color(0xFFE3EDFA);
  static const rougePale = Color(0xFFFBE7E7);

  // Mode sombre
  static const surfaceSombre = Color(0xFF16222B);
  static const surfaceSombreHaute = Color(0xFF1D2B36);
  static const filetSombre = Color(0xFF2B3A45);
  static const texteSombre = Color(0xFFE4EAEC);
  static const texteSombreDoux = Color(0xFFA7B4BA);
  static const vertLumineux = Color(0xFF86C9A8);
  static const vertSombre = Color(0xFF1A3A2F);
  static const bleuLumineux = Color(0xFF8AB8F0);
  static const rougeLumineux = Color(0xFFF2A0A0);
}
