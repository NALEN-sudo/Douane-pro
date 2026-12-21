# Rapport d'extraction du TEC SH 2022 (version Guinée)

Source : `documents/official/tarif/tec-sh2022-guinee.pdf` (SHA-256 `305caa525d340046dd206c34525798f8800bb04f1daa9fe764cd4eb8eba659c9`), 414 pages.

## Contrôles

- lignes tarifaires : **6379**
- codes en double : **0**
- ordre croissant des codes : **True**
- chapitres : **97**
- sections : **21**
- positions (XX.XX) : **1226**
- catégorie et DD cohérents (0→0, 1→5, 2→10, 3→20, 4→35) : **6356 / 6379**
- lignes sans libellé : **0**
- positions sans intitulé : **0**
- positions dont l'intitulé commence par une minuscule (coupé ?) : **0**
- positions dont l'intitulé est repris de leur ligne unique : **235**
- rangées avec valeurs mais sans code (signalées, non importées) : **10**
- dont intitulés dont les sous-positions ont un code : **7**
- libellés dont tous les mots figurent sur la page source : **6375 / 6379**
- fragments de valeurs sur des intitulés (ignorés) : **10**
- lignes hors des chapitres trouvés : **0**

## Répartition des valeurs par colonne

- cat : 1 (2371), 3 (2309), 2 (1464), 4 (132), 0 (102), 22 (1)
- us : kg (4706), u (1446), m3 (55), 2u (47), m² (44), l (33), m (12), m2 (11), Kg (8), carat (8), m3(*) (5), - (1), kWh (1), 1000u (1), u(jeu) (1)
- dd : 5 (2374), 20 (2301), 10 (1469), 35 (132), 0 (102), 15 (1)
- rtl : 2% (6379)
- ac : ex (6294), 5% (30), 47% (21), 35% (14), 15% (14), 135 (3), 334 (1), 141 (1), 224 (1)
- tva : 18% (6105), ex (274)
- pc : 0,50% (6379)
- ca : 0,25% (6379)
- dfe : 2% (6369), 3% (10)

## Anomalies (10)

- p. 97 : rangée tarifaire sans code dans le document : « --- Essence d'auto ordinaire » (2 kg 10 2% 334 18% 0,50% 0,25% 2%)
- p. 157 : rangée tarifaire sans code dans le document : « chlorofluorocarbures(CFC) ou d’hydrochlorofluorocarbures (HCFC) : » (2 kg 10 2% ex 18% 0,50% 0,25% 2%)
- p. 185 : rangée tarifaire sans code dans le document : « - Portes et leurs cadres, chambranles et seuils » (3 kg 20 2% ex 18% 0,50% 0,25% 2%)
- p. 186 : rangée tarifaire sans code dans le document : « - Statuettes et autres objets d'ornement, en bois » (3 kg 20 2% ex 18% 0,50% 0,25% 2%)
- p. 372 : rangée tarifaire sans code dans le document : « - Tracteurs à chenilles: » (1 u 5 2% ex 18% 0,50% 0,25% 2%)
- p. 385 : rangée tarifaire sans code dans le document : « - Bateaux à voile, autres que gonflables, même avec moteur auxiliaire : » (3 u 20 2% ex 18% 0,50% 0,25% 2%)
- p. 393 : rangée tarifaire sans code dans le document : « - Autres instruments et appareils » (1 u 5 2% ex 18% 0,50% 0,25% 2%)
- p. 403 : rangée tarifaire sans code dans le document : « - Sièges pivotants, ajustables en hauteur » (3 u 20 2% ex 18% 0,50% 0,25% 2%)
- p. 403 : rangée tarifaire sans code dans le document : « - Sièges autres que le matériel de camping ou de jardin, transformables en lits » (3 u 20 2% ex 18% 0,50% 0,25% 2%)
- p. 405 : rangée tarifaire sans code dans le document : «  » (3 kg 20 2% ex 18% 0,50% 0,25% 2%)

Catégorie et DD incohérents : 1802.00.00.00, 1803.10.00.00, 1803.20.00.00, 1804.00.10.00, 1804.00.20.00, 1804.00.90.00, 3808.59.19.00, 3808.91.19.10, 3808.91.19.20, 3808.91.19.90, 3808.94.10.00, 3808.94.90.00, 3808.99.10.00, 3808.99.90.00, 4811.60.90.00, 5109.10.00.00, 5109.90.00.00, 5211.20.00.00, 8002.00.00.00, 8418.69.00.00, 8704.42.20.00, 9402.90.00.00, 9610.00.00.00
Codes en double : aucun
Lignes sans libellé : aucune
Libellés avec mots introuvables sur la page : [('0704.10.00.00', ['Choux-fleurs']), ('0707.00.00.00', ['Concombres']), ('2206.00.91.00', ['Vin']), ('7020.00.10.00', ['Flotteurs'])]

## Rangées avec valeurs mais sans code

- p. 97 : « --- Essence d'auto ordinaire » (2 kg 10 2% 334 18% 0,50% 0,25% 2%) : rangée tarifaire sans code (à vérifier)
- p. 157 : « chlorofluorocarbures(CFC) ou d’hydrochlorofluorocarbures (HCFC) : » (2 kg 10 2% ex 18% 0,50% 0,25% 2%) : rangée tarifaire sans code (à vérifier)
- p. 185 : « - Portes et leurs cadres, chambranles et seuils » (3 kg 20 2% ex 18% 0,50% 0,25% 2%) : intitulé de sous-positions portant des valeurs (ignorées)
- p. 186 : « - Statuettes et autres objets d'ornement, en bois » (3 kg 20 2% ex 18% 0,50% 0,25% 2%) : intitulé de sous-positions portant des valeurs (ignorées)
- p. 372 : « - Tracteurs à chenilles: » (1 u 5 2% ex 18% 0,50% 0,25% 2%) : intitulé de sous-positions portant des valeurs (ignorées)
- p. 385 : « - Bateaux à voile, autres que gonflables, même avec moteur auxiliaire : » (3 u 20 2% ex 18% 0,50% 0,25% 2%) : intitulé de sous-positions portant des valeurs (ignorées)
- p. 393 : « - Autres instruments et appareils » (1 u 5 2% ex 18% 0,50% 0,25% 2%) : intitulé de sous-positions portant des valeurs (ignorées)
- p. 403 : « - Sièges pivotants, ajustables en hauteur » (3 u 20 2% ex 18% 0,50% 0,25% 2%) : intitulé de sous-positions portant des valeurs (ignorées)
- p. 403 : « - Sièges autres que le matériel de camping ou de jardin, transformables en lits » (3 u 20 2% ex 18% 0,50% 0,25% 2%) : intitulé de sous-positions portant des valeurs (ignorées)
- p. 405 : «  » (3 kg 20 2% ex 18% 0,50% 0,25% 2%) : rangée tarifaire sans code (à vérifier)
