# Prompter 0.1 — Proposition pour macOS

## Expérience à valider

Sur un seul écran, garder les notes près de la caméra pendant une présentation. Ouvrir prototype/index.html dans un navigateur. Le haut du panneau bascule entre lecture et format compact. Le compteur indique le mot courant dans la section. La molette et les chevrons déplacent la lecture. Une intervention manuelle interrompt la lecture automatique. La flèche circulaire revient au premier mot. Le défilement automatique de la démo reste dans la section choisie et avance toutes les 430 ms.

La page simule un bureau. Elle contient une copie du document exemple, sans import dynamique. Aucune capture, connexion à un modèle, écoute micro ou gestion de fenêtres natives.

## Format proposé .prompter.md

Texte UTF-8. Accepter LF et CRLF. Ignorer les lignes vides entre blocs. Le premier élément est un titre unique de forme `# Titre`. Exiger au moins une section.

- `## Nom {#identifiant}` ouvre une section et clôt la précédente. Identifiant unique conforme à `[a-z][a-z0-9-]*`, stable au renommage et au déplacement.
- Zéro à plusieurs lignes `? Question` immédiatement sous le titre donnent des indices de recherche. Ne jamais les lire dans le prompteur.
- Le corps obligatoire contient le texte à prononcer. Une ligne vide sépare les paragraphes. Les autres signes Markdown restent littéraux en 0.1. Réserver les préfixes de titre et de question en début de ligne.
- Refuser un titre vide, une question vide ou mal placée, un identifiant invalide ou en double et une section sans texte. Afficher le numéro de ligne et conserver le dernier document valide.
- L’éditeur futur doit préserver l’ordre, les identifiants, les questions et les paragraphes après sauvegarde et réouverture. Le fichier reste utilisable dans un éditeur texte.

Voir ../entretien.prompter.md. Le lecteur intégré à la maquette est limité au jeu d’exemples avec une question par section. Il ne valide pas la grammaire.

## Suivi et critères de recette

1. Lecture manuelle toujours disponible, même sans réseau ou si le micro est refusé.
2. Suivi lexical facultatif. Vérifier la disponibilité locale de la langue et des ressources Apple. Demander le micro à l’activation. Si indisponible, expliquer le retour au manuel sans envoyer d’audio à distance.
3. Dans la démo, saisir une transcription. Ignorer casse, accents et ponctuation, séparer les traits d’union, rapprocher 5 et cinq et simplifier le s final. Chercher une plus longue sous-séquence commune parmi les 40 mots à partir du curseur. Exiger trois positions distinctes contenant un terme normalisé d’au moins trois caractères. Avancer au dernier repère. Ces seuils expérimentaux peuvent accepter des mots trop fréquents. Pour le natif, tester les répétitions, les résultats provisoires révisés et les hésitations. En cas de doute, conserver la position.
4. Navigation sémantique optionnelle. Séparer la parole du lecteur et les questions de l’interlocuteur. Confirmer la source audio et obtenir les autorisations nécessaires avant toute écoute. Rechercher sur titres, questions et corps. Accepter uniquement un identifiant existant ou une absence de résultat. Si plusieurs sections sont plausibles ou si la réponse manque, rester en place. Ne jamais générer de réponse. Prévoir un retour au passage précédent. Le fournisseur et le seuil de confiance restent à définir.
5. Essais depuis Présentation. La phrase préremplie doit atteindre « mobiles ». Après réinitialisation, « Mon métier consiste à coder pour les téléphones depuis un lustre » doit laisser le curseur en place. La question sur un imprévu ouvre Difficulté. La question sur la disponibilité conserve section et mot. Les associations de questions sont prédéfinies dans la maquette.

## Fenêtre et confidentialité

Tester un panneau flottant AppKit sans prise de focus au-dessus des applications, en plein écran, avec Stage Manager et lors des changements de bureau. Centrer sous la caméra ou au sommet de l’écran sans encoche. Ne jamais dessiner du contenu utile sous le capteur.

Privilégier la capture de la seule fenêtre de présentation. En partage du bureau entier, considérer les notes comme potentiellement visibles. Ne jamais afficher de garantie de confidentialité sur la seule base du niveau de fenêtre. Prévoir un raccourci pour masquer immédiatement les notes. Pour chaque combinaison de macOS, outil de réunion et mode de capture, contrôler depuis un deuxième participant avec des notes fictives, y compris pendant les transitions et le passage en plein écran. Consigner versions et résultats. Aucune combinaison native validée en 0.1.

Références Apple — [AppKit](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/canjoinallapplications), [ScreenCaptureKit](https://developer.apple.com/documentation/screencapturekit/sccontentfilter), [SharingType](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum), [SpeechAnalyzer](https://developer.apple.com/videos/play/wwdc2025/277/).
