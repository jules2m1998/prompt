# Prompt 0.6 — Expérience macOS

[Comparatif interactif](../../comparaison.html) · [Maquette](../../prototype/index.html) · [Plan de validation](Validation-macOS.md)

## Priorité

Pendant un entretien, la personne doit pouvoir interrompre une phrase, écouter une question et retrouver le mot suivant sans chercher sa position. Le critère décisif est la continuité de la lecture. Une réponse exacte proposée trop tard, trop visiblement ou en déplaçant le texte sans accord constitue un échec.

### Décisions issues des échanges

- macOS en premier. L’expérience iPhone vient après validation sur Mac. Le nom retenu est Prompt et son icône est [le colibri à l’encre S3](../../identite/Prompt/README.md).
- Fond noir au niveau de l’encoche, raccords concaves en haut, texte blanc à lire et gris pour les blocs franchis. Un bloc peut inclure des mots omis.
- Largeur centrée réglable par les côtés. Hauteur réglable par le bas ou en lignes. Maintien du mot courant lors d’un changement de dimensions.
- La lecture manuelle doit rester disponible sans réseau, micro ou compte. Le suivi lexical doit fonctionner indépendamment d’un modèle de langage.
- Suggestions indépendantes. Préparer les aperçus avant l’appel et afficher une idée concrète. Éviter toute étiquette technique dans la lecture. L’absence de réponse dans les notes impose l’abstention.
- Casque ou écouteurs requis pour le mode conversation à deux sources. Le micro du Mac reste utilisable. Pas de prise en charge initiale des haut-parleurs.
- La personne doit pouvoir lire ses notes sur le même écran que sa présentation. L’objectif de confidentialité exige une vérification de la capture effective.

### Choix proposés en 0.6 à évaluer

Une bibliothèque dans une fenêtre classique, une commande près de l’heure et une seule session active. Quatre documents d’exemple permettent d’essayer les parcours sans autorisation. Au premier lancement natif, proposer le guide une fois et permettre de le passer. La maquette commence directement dans la bibliothèque pour faciliter la comparaison. L’illustration, la couleur d’action et les valeurs initiales sont des propositions.

## Thèmes

![Clair](../apercus/v6/bibliotheque-light.png)

![Sombre](../apercus/v6/bibliotheque-dark.png)

Système suit le choix d’apparence de l’environnement. Clair et Sombre le remplacent explicitement. Un changement de thème ne doit ni arrêter une lecture, ni fermer un brouillon, ni modifier les dimensions. Le sélecteur du bureau est un outil de démonstration. Dans le produit natif, l’option se trouve dans Réglages. Ouvrir les réglages depuis une session met celle-ci en pause pour pouvoir vérifier le texte.

| Élément | Clair | Sombre | Raison |
|---|---|---|---|
| Fond de fenêtre | #FBFBFD | #202125 | Distinguer la fenêtre de lecture des surfaces d’édition |
| Texte principal | #1D2028 | #F5F5F6 | Lecture sur les deux fonds |
| Texte secondaire | #606571 | #ADAFB9 | Garder les durées et les indications lisibles |
| Sélection | #FFFFFF | #393B43 | Repérer la ligne active sans modifier la structure |
| Accent de texte | #1265D7 | #75B6FF | Actions et sélection |
| Encoche | #000000 | #000000 | Continuité avec le capteur |
| Mots franchis et restants | #84848B et #FFFFFF | Identiques | Conserver le même repère pendant la prise de parole |

Les valeurs sont celles du prototype web. En natif, privilégier les couleurs sémantiques pour les surfaces système. Tester aussi « Augmenter le contraste », « Réduire la transparence » et « Réduire les animations ». L’état d’une suggestion épinglée doit être formulé par le libellé Détacher. La couleur seule ne suffit pas. Une option de repérage supplémentaire, comme un trait sous le mot courant, mérite un essai avec des personnes ayant une basse vision.

## Les sept écrans

| Vue | Intention | Action et résultat |
|---|---|---|
| [Premiers pas](../../prototype/index.html#decouvrir) | Essayer avant d’accorder des permissions | L’exemple ouvre la préparation. Le guide reste accessible depuis Découvrir. |
| [Bibliothèque](../../prototype/index.html#bibliotheque) | Retrouver vite ses notes | Rechercher dans le document, filtrer par favoris ou ouverture récente, trier par durée ou titre. Le titre ouvre la préparation. Le triangle passe à la configuration. |
| [Préparation](../../prototype/index.html#preparation) | Vérifier ce qui sera visible | Modifier le texte, contrôler la capsule et exporter. Bibliothèque conserve dans l’onglet. Continuer prépare une session. |
| [Session](../../prototype/index.html#session) | Choisir les sources et le point de départ | Choisir section et mode de lecture. Les suggestions sont désactivées au départ. Une question indexée et la confirmation du casque sont nécessaires pour la simulation à deux sources. |
| [Lecture](../../prototype/index.html#lecture) | Garder les yeux près de la caméra | Le raccourci de démonstration ouvre un exemple déjà préparé avec suggestion fictive. La lecture reste indépendante des questions. |
| [Barre des menus](../../prototype/index.html#menu) | Revenir, régler ou terminer | Le symbole reprend l’encoche et trois lignes. Retrouver la session conserve le mot. Terminer efface le point de retour et les suggestions. |
| [Réglages](../../prototype/index.html#reglages) | Adapter le confort sans réécrire le document | Choisir l’apparence, le corps, le rythme, le nombre de lignes et le mouvement. Les valeurs par défaut sont récupérables. |

### Bibliothèque et édition

Le favori ne change pas l’ordre du document. Le tri temporel concerne les ouvertures dans l’onglet. L’estimation est la somme des mots des réponses divisée par le débit configuré. Les questions, aperçus et pauses sont exclus. Ce chiffre ne prédit pas la durée d’un entretien. Le bandeau de reprise prime sur la dernière ouverture tant qu’une session est suspendue.

La maquette conserve les notes en mémoire. « Exporter » crée une copie. Les changements sont perdus au rechargement. Pour le natif, proposer une bibliothèque indexant des fichiers choisis par la personne, avec sauvegarde coordonnée, gestion des documents déplacés et possibilité de retirer une référence sans effacer le fichier. Si le fichier est modifié ailleurs, conserver le brouillon local et proposer de comparer ou d’enregistrer une copie. Ne jamais écraser silencieusement la modification externe.

### Avant l’appel

| Choix | Entrées nécessaires dans le natif | Résultat si indisponible |
|---|---|---|
| Manuel | Aucune | Molette, clavier et choix explicite de section |
| Automatique | Débit | Pause et reprise manuelles |
| Suivi vocal | Micro et transcription locale disponible | Expliquer l’indisponibilité et conserver le manuel |
| Suggestions | Source distante choisie, accord des participants, moyens locaux de recherche et casque confirmé | Conserver la lecture, afficher la raison de l’indisponibilité |

La maquette de session propose les suggestions seulement si une question a été préparée, car les correspondances sont préétablies. Le produit pourra chercher aussi dans les réponses sans question si les essais valident la précision. Aucun traitement distant implicite. L’application doit signaler clairement l’écoute et permettre de l’arrêter même si la fenêtre principale est fermée.

### Pendant l’appel

Le contrôleur possède deux positions indépendantes. Le lecteur suit le document actif. Le panneau secondaire contient un extrait accompagné de la question. Une nouvelle suggestion peut remplacer une capsule repliée. Pendant la consultation, seule la plus récente des autres suggestions pertinentes attend. Un doublon de la réponse visible ne doit pas supprimer cette attente.

| Événement | Effet sur la lecture | Effet sur la suggestion |
|---|---|---|
| Question distante sans correspondance | Aucun | Aucune réponse inventée. Retirer l’ancienne capsule repliée |
| Question pertinente pendant la lecture | Continuer la progression | Afficher un aperçu, sans son ni prise de focus |
| Survol ou focus clavier | Aucun | Afficher l’extrait intégral de la section |
| Départ du pointeur | Aucun | Refermer après 200 ms sauf épinglage |
| Lire près de la caméra | Sauver section et mot, charger la réponse en pause | Fermer ou présenter l’attente |
| Nouvelle réponse avant reprise | Garder le premier point de retour | Présenter la réponse choisie |
| Reprendre | Restaurer exactement le mot mémorisé en pause | État indépendant |
| Changement manuel de section | Annuler les alignements périmés | Écarter toute recherche liée à un ancien document |
| Retour bibliothèque | Suspendre et garder une copie de lecture | Masquer la capsule |
| Terminer | Libérer l’audio dans le natif, effacer les positions | Annuler les recherches et vider la file |

Une session en pause utilise la version du document au moment du lancement. Corriger un document dans la bibliothèque et rouvrir la session précédente ne doit pas décaler son curseur. Pour utiliser le texte modifié, lancer une nouvelle session. En natif, si la révision diffère, distinguer explicitement « Reprendre la version en pause » et « Lancer la version modifiée ».

## Mouvement, saisie et limites

- Encoche déployée par défaut à 580 px et quatre lignes. Compact à 244 × 33, puis encoche seule à 150 × 30. Les valeurs sont des dimensions CSS exploratoires. En natif mesurer la zone utile de l’écran et ne placer aucun contrôle sous le capteur.
- Un glissement latéral reste symétrique autour du centre. Le glissement vertical incrémente par ligne. Le repère est un mot, jamais un pourcentage de pixels.
- Corps réglable de 17 à 32 px dans la démo, initialement 23. Débit de 70 à 220 mots par minute, initialement 140. L’automatique s’arrête à la fin de la section pour éviter une transition non désirée.
- Le fond de l’encoche descend en environ une demi-seconde. La capsule s’ouvre en environ 280 ms. Les poignées suivent immédiatement le pointeur. Respecter la réduction des animations même si le réglage interne est inactif.
- Dans la démo, / cible la recherche, les flèches gauche et droite avancent ou reculent d’un mot, Espace pilote la lecture hors des contrôles interactifs. Échap ferme la couche active avant de réduire l’encoche. Le menu reste accessible près de l’heure.
- Les commandes au bas de la maquette, la diapositive et le bureau simulé sont des outils de revue. Une simulation d’affichage public n’établit jamais qu’un tiers ne reçoit pas les notes.
