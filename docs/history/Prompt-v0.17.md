# Prompt 0.17 · Un Mac, deux points de vue

[Sans partage](../../visio.html#appel-light) · [Fenêtre seule](../../visio.html#fenetre-light-question) · [Bureau entier](../../visio.html#bureau-dark-question)

La comparaison illustre la surface partagée depuis un seul écran. Elle est indépendante du document réel et ne reçoit aucun flux de réunion. La vue distante montre une hypothèse de capture, sans les commandes du logiciel du destinataire. Les avatars remplacent la vidéo. Ne jamais partager cette page de comparaison pour garder des notes confidentielles, car les deux vues font partie de la même page.

## Scénario de revue

1. En appel sans partage, chaque personne voit l’avatar de l’autre. Le lecteur garde le panneau au-dessus de l’appel.
2. Partager la fenêtre du diaporama. Faire apparaître la suggestion, la survoler puis cliquer pour l’épingler. La vue distante montre uniquement le diaporama dans ce scénario.
3. Passer au bureau entier. Reproduire le cas défavorable où les deux personnes voient aussi les notes et toute réponse dépliée.
4. Appuyer sur H. Masquer ensemble le texte et la suggestion. Changer de source, puis de diapositive avec les flèches. Garder le panneau masqué jusqu’à une demande explicite de retour.

## Contrat pour la version native

Le sélecteur de modes, les deux vues, le bouton de partage et les alertes conditionnelles appartiennent au simulateur. Prompt ne pilote pas le partage d’un outil tiers. Garder le conseil de partager uniquement la fenêtre du diaporama dans la configuration. Aucun indicateur de confidentialité déduit du statut d’une fenêtre.

Prévoir une commande de masquage immédiat sans animation de sortie. Elle doit couvrir le panneau, les suggestions, les réglages et les autres surfaces de notes. Suspendre le défilement et mémoriser le mot courant. Empêcher une nouvelle suggestion ou un retour au premier plan de rouvrir une surface masquée. Distinguer cette commande de la fin de partage et de la coupure audio. La lettre H est réservée à la page de démonstration. Choisir et tester une combinaison native qui ne gêne pas la frappe.

## Validation encore nécessaire

Appliquer le [protocole macOS](Validation-macOS.md) sur deux appareils. Vérifier le résultat reçu dans chaque outil avec des notes fictives, y compris au survol, au changement de fenêtre, à l’entrée en plein écran, pendant les transitions et au masquage. Avec un bureau entier, présumer les notes visibles. Si le périmètre n’est pas certain, arrêter le partage avant de réafficher Prompt.

- [Apple](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum/none) classe l’ancien réglage de partage comme obsolète. Ne pas s’y fier pour masquer Prompt.
- Options de source à vérifier selon le client utilisé chez [Google Meet](https://support.google.com/a/users/answer/12813816), [Zoom](https://support.zoom.com/hc/en/article?id=zm_kb&sysparm_article=KB0059642) et [Microsoft Teams](https://support.microsoft.com/en-us/teams/meetings/present-content-in-microsoft-teams-meetings).

Exécuter `node tests/visio.cjs` avec Playwright et Chrome pour contrôler la simulation en clair et sombre. [Aperçus](../apercus/visio).
