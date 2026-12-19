# Mission pour Claude Code · Tester le masquage de Prompt sur Mac

Travaille dans le projet Prompt ouvert sur mon Mac. Réalise, compile et lance un petit prototype macOS natif autonome en Swift. Je veux déterminer si je peux lire mes notes près de la caméra pendant que mon interlocuteur voit le bureau physique complet, y compris le contenu animé derrière mes notes, sans voir le prompteur.

Cette mission précède l’implémentation complète. Elle est prioritaire sur les autres étapes du plan. Lis `CLAUDE.md` et la piste A de `docs/Partage-integral.md`. Travaille uniquement dans `experiments/PromptCaptureLab/`. Préserve les fichiers existants. Ne développe ni l’application principale, ni les pistes B et C, ni les fonctions vocales. N’installe aucune dépendance externe.

## 1. Construire l’expérience

- Vérifie les versions de macOS, du SDK et de Swift sur cette machine. Choisis le projet natif le plus simple à relancer avec les outils disponibles. Privilégie Swift Package Manager et AppKit. Fournis une commande de lancement unique depuis la racine du dépôt.
- Crée une fenêtre de fond publique distincte avec une mire quadrillée, des lettres bien lisibles, une barre colorée en mouvement et un compteur qui évolue jusque dans la région que couvrira le panneau. Répète le compteur hors de cette région pour comparer. Garde des repères publics visibles pour délimiter la zone testée. Évite la partie physiquement occultée par la caméra.
- Place un NSPanel flottant indépendant, noir, sans bordure, centré en haut de l’écran, de largeur proche de 580 points. Il doit rester lisible quand une autre application a le focus. Affiche en blanc « NOTE PRIVÉE — 742 » et une ligne défilante. Ajoute une capsule dépliable « SUGGESTION — 391 » avec du texte fictif. Les deux marqueurs doivent être entièrement visibles localement en mode de test.
- Sur la fenêtre publique, hors de la zone testée, affiche le mode sélectionné et les commandes. Aucun marqueur privé ne doit apparaître dans ce tableau de bord, le titre, les journaux ou les messages d’erreur.

## 2. Comparer trois états à géométrie identique

1. **Référence** — panneau retiré. Je vois la mire complète.
2. **Témoin** — panneau visible avec protection désactivée. Je dois pouvoir confirmer chez le destinataire que le test détecte bien les deux marqueurs.
3. **Masque expérimental** — même panneau, même contenu et même position. Seule la protection change. Je dois toujours voir les marqueurs localement.

Utilise des boutons et les touches locales 1, 2 et 3. Prévois S pour la suggestion, A pour répéter les animations d’ouverture, de défilement et de fermeture, H pour masquer immédiatement toutes les surfaces privées et arrêter la boucle, et un moyen évident de quitter. Indique quand les raccourcis nécessitent le focus. Au démarrage, affiche la référence. Ne passe jamais automatiquement du mode expérimental au témoin.

## 3. Hypothèse technique à reproduire

Consulte [la propriété publique AVFoundation](https://developer.apple.com/documentation/avfoundation/avsamplebufferdisplaylayer/preventscapture) et [l’expérience décrivant le masque](https://zenn.dev/d_date/articles/macos-capture-protection-preventscapture?locale=en). Vérifie les API avec le SDK installé. Si l’article est inaccessible, poursuis avec le protocole ci-dessous et indique les écarts.

- Expérimente une couche AVSampleBufferDisplayLayer avec preventsCapture activé, utilisée comme masque de la couche racine du contenu privé. Fournis une véritable image opaque avec alpha maximal, par exemple une trame vidéo synthétique créée en mémoire avec Core Video et Core Media. Une simple couleur de fond de la couche ne teste pas cette hypothèse. Aucune caméra nécessaire.
- Pour le témoin, utilise si possible la même composition avec preventsCapture désactivé. Si ce témoin échoue, vérifie aussi un panneau ordinaire sans masque afin d’isoler un problème de rendu.
- Rends le panneau lui-même transparent, sans fond système ni ombre système. Dessine l’intégralité du fond noir, du texte, des coins, des contrôles, de la suggestion et des animations dans la hiérarchie masquée. Évite les fenêtres auxiliaires non couvertes. Garde la mire indépendante du masque.
- Vérifie l’état du rendu, la géométrie, les changements d’échelle et la réapparition après veille. Prépare le masque avant d’afficher le contenu expérimental. En cas d’erreur détectée, retire le contenu privé et signale l’échec. Ne présente jamais le statut du moteur de rendu comme une preuve de confidentialité.
- Utilise uniquement des API publiques. Ne fonde pas le résultat sur NSWindow.sharingType = .none, le niveau flottant, un recadrage, un filtre de capture contrôlé par le prototype ou une détection qui masquerait aussi mes notes localement. Le véritable test est effectué par un outil indépendant qui partage l’écran entier.

## 4. Vérifier sur mon Mac

Compile et lance le prototype si l’environnement le permet. Vérifie ce que tu peux observer toi-même. Ne démarre aucune réunion, capture du bureau ou installation et ne modifie aucune permission système à ma place. L’application de test ne doit demander aucun accès audio, vidéo, accessibilité ou enregistrement d’écran.

Prépare un guide très court pour que je réalise les vérifications restantes avec du contenu fictif et un deuxième appareil. Fermer les documents personnels et couper les notifications avant le partage. Utiliser un participant informé et obtenir l’accord nécessaire avant tout enregistrement.

Pour chaque outil, sélectionner **l’écran physique entier** une fois et ne plus changer la source. Tester successivement 1, 2 puis 3. Déplier la suggestion, activer les animations, changer d’application et revenir. Observer le flux sur l’autre appareil. Tester H séparément. Une capture locale réussie ne valide pas une visioconférence.

Consigner séparément capture d’écran macOS, enregistrement d’écran, Zoom, Google Meet dans Chrome et Teams. Pour chacun, noter les versions, le mode de partage, la visibilité locale des deux marqueurs, leur présence à distance, l’état du fond animé et les artefacts. Si possible, examiner les transitions image par image côté réception.

- **Réussi sur cette configuration** — témoin visible à distance, mode expérimental lisible localement, aucun marqueur ni trace du panneau à distance, mire sous-jacente complète et animée.
- **Échec** — même une seule image privée visible, rectangle noir, ombre résiduelle, fond artificiellement figé ou disparition des notes sur le Mac.
- **Non concluant** — témoin absent, mauvaise source, vue distante non vérifiable ou qualité insuffisante.
- **Non testé** — essai non réalisé. Ne préremplis aucun succès.

## 5. Livrer puis s’arrêter

Laisse le code, un README avec la commande exacte et les raccourcis, et un fichier RESULTATS.md avec la matrice des essais. Distingue compilation, lancement, vérification locale et résultats côté destinataire. Signale tout blocage précis. Si le prototype fonctionne, termine ta réponse par les trois premiers gestes que je dois effectuer pour comparer la référence, le témoin et le masque. Attends mes observations avant de commencer le produit complet.
