# Prompt 0.11 · Suivi de lecture en français

## Décision validée

L’éditeur garde les repères colorés. La lecture et la répétition utilisent le [style B minimaliste](Styles-lecture.md) par défaut. Dans le panneau noir, l’ambre est réservé aux mots encore à accentuer. L’option couleur du banc de démonstration permet de revoir l’ancienne proposition. Aucun choix de style n’est enregistré dans le fichier.

## Comment essayer

[Essai clair](../../prototype/index.html#suivi-light) · [Essai sombre](../../prototype/index.html#suivi-dark) · [Document utilisé](../../entretien.prompter.md)

Un clic sur un exemple remet la première section à la position de départ du scénario et applique la transcription. « Tester ce passage » reprend à la position actuelle. Pour comparer deux formulations à partir du même endroit, utiliser « Revenir au début » entre les essais. Dans le panneau d’essai, les mots retrouvés sont en couleur et les mots omis en gris. Dans le prompteur tous les mots franchis passent au gris. Le compteur indique le prochain mot, avec un plafond au dernier mot.

Le panneau de diagnostic et la liste des scénarios sont réservés à la maquette. Les voix sont indiquées par une source simulée. L’essai n’acquiert aucun son et ne mesure ni la transcription ni la séparation des voix.

| Scénario | Mots déjà franchis | Après | Résultat attendu |
|---|---:|---:|---|
| Mots sautés | 0 | 18 | Le prochain mot est « J’aime » malgré les omissions et le chiffre 5 |
| Hésitation | 0 | 7 | « Euh » et le faux départ sont ignorés |
| Répétition | 7 | 7 | L’utilisateur redit son introduction |
| Interruption | 7 | 7 | L’interlocuteur cite précisément la suite |
| Reformulation | 7 | 7 | Même idée, trop peu de mots en commun |
| Reprise | 18 | 24 | Le prochain mot est « du » |
| Silence | 7 | 7 | Le lecteur garde la main |

## Proposition fonctionnelle pour Claude

Séparer la transcription de l’alignement. Dans le moteur Swift, recevoir une transcription avec son origine, son intervalle temporel, son caractère provisoire ou stable, l’identifiant de session, la révision du texte et la révision du curseur. Produire une proposition de position, la liste des mots associés et le motif d’abstention. L’interface applique uniquement les propositions encore valides.

1. Dans le premier essai natif, choisir la langue du lecteur, vérifier la disponibilité des ressources locales, indiquer un éventuel téléchargement et proposer le mode manuel si le service est indisponible. Suivre le [protocole macOS](Validation-macOS.md). Aucun compte externe requis pour cette fonction.
2. Le microphone alimente le suivi. La source distante est réservée aux suggestions. En appel à deux sources, exiger un casque ou des écouteurs. Ne jamais déduire la source de la seule ponctuation d’une question.
3. Les résultats provisoires peuvent être remplacés. Réconcilier les segments par leur intervalle et appliquer chaque segment stabilisé une seule fois. Ignorer les doublons, le silence, les résultats d’une session fermée et les révisions périmées. Ne pas laisser une correction tardive ramener le texte en arrière.
4. Un geste manuel prévaut immédiatement. Avancer la révision du curseur, vider les hypothèses en attente et reprendre à la nouvelle position avec le prochain segment. Une pause explicite suspend le suivi. Les symboles de respiration ne commandent aucune attente fixe en suivi vocal.
5. Comparer uniquement les mots prononçables de la section. Préserver les accents et la ponctuation de l’affichage. Conserver la correspondance entre les fragments normalisés et les mots affichés, y compris « full-stack ». Ne pas avancer sur des mots-outils isolés ou un passage ambigu. Demander un déplacement manuel en cas de doute persistant. Aucune recherche intersections par défaut. La case de recherche élargie dans l’ancien simulateur « Ma voix » reste expérimentale.
6. Rapprocher le dernier mot identifié de la ligne de lecture sans déplacer le panneau. Ne pas passer automatiquement à la prochaine section à sa fin.

## Hypothèses à mesurer

Dans [suivi.js](../../prototype/suivi.js), la fenêtre porte sur 40 mots à partir du curseur. L’essai considère les 60 derniers fragments entendus et amorce la recherche dans les 13 premières positions. Il demande au minimum trois positions distinctes et deux termes significatifs différents, avec un troisième pour une avance au-delà de 13 mots. Les candidats sont départagés par les termes distinctifs, puis la couverture et la proximité. Ces valeurs facilitent l’essai et restent à calibrer. La conversion de 5 en « cinq » est un exemple limité.

Cas à étudier avant livraison native : groupes de mots identiques à deux endroits, corrections successives, mots composés, accents régionaux, chiffres, longs silences et débit élevé. Une répétition identique dans la suite des notes peut encore être prise pour une avancée. Sur des enregistrements consentis, mesurer les faux déplacements et la latence de reprise. Les tests de texte ne donnent aucun taux de reconnaissance vocale.

## Vérification

Exécuter `node --test tests/suivi.cjs tests/format.cjs` puis `node tests/essai.cjs` avec Playwright et Chrome. Le premier groupe isole les décisions du moteur, y compris les entrées provisoires et périmées. Le second vérifie les deux thèmes, les sept scénarios et le changement manuel de source.
