# Prompter 0.2 — Lecture sur Mac

Cette révision complète [la version 0.1](Prompter-v0.1.md) et remplace ses règles de présentation et de suivi. Le format de fichier reste inchangé. La [maquette](../../prototype/index.html) fonctionne localement, sans micro, réseau, serveur MCP ou modèle. Les paramètres sont réinitialisés au rechargement.

## Panneau et gestes

- Lecture par défaut sur 580 px et quatre lignes. Le centre du panneau reste sous la caméra. Les raccords du haut sont concaves, les coins inférieurs convexes. Préserver une zone libre autour du capteur.
- Tirer l'un des bords latéraux déplace l'autre symétriquement. Largeur minimale de 350 px si la fenêtre le permet. Laisser 24 px de marge de chaque côté au minimum. Recalculer les retours à la ligne sans perdre le mot courant.
- Tirer la poignée du bas ajuste la hauteur par ligne entière. Le champ numérique lit et modifie la même valeur. La maquette autorise 1 à 12 lignes selon l'espace disponible. Une ligne correspond à 32 px sur grand écran. Ces bornes sont des hypothèses de conception.
- Garder visibles le menu des sections, le recul d'un mot, lecture/pause, l'avance d'un mot, la hauteur et la reprise au début de la section. Les commandes de démonstration au bas de la page ne feront pas partie de la fenêtre flottante.
- Cliquer en haut réduit le panneau ou le rouvre. Échap ferme d'abord le panneau de test éventuel, puis passe de la lecture au format compact (244 × 33), puis à l'encoche seule (150 × 30). Un clic rouvre la lecture. La réduction suspend la lecture et conserve position et dimensions.
- Déploiement depuis le haut, largeur sur 480 ms, hauteur sur 510 ms avec 35 ms de retard, apparition progressive du texte. Pendant le glissement, suivre le pointeur sans délai. Respecter le réglage de réduction des animations.
- L'onde colorée représente une activité simulée. Dans l'application native, réserver l'indicateur vocal au micro effectivement actif et le faire réagir au niveau sonore lissé. Distinguer visuellement micro coupé, écoute silencieuse et parole. Ne pas laisser croire que la voix est analysée pendant une lecture manuelle.

## Position et navigation

Le curseur est la frontière entre les mots franchis (gris) et les mots à lire (blanc). Seul un bloc est validé, sans prétendre que chaque mot gris a été prononcé. Après une correspondance, avancer juste après le dernier mot identifié. Une intervention manuelle arrête l'avance automatique.

La démo compare une transcription saisie à une fenêtre de 40 mots par section, à partir du curseur dans la section courante et du début ailleurs. Elle aligne les mots dans l'ordre avec des omissions. Trois positions correspondant à des termes d'au moins trois caractères sont nécessaires. Si la recherche intersections est cochée, changer de section uniquement si le meilleur score est au moins trois et dépasse le deuxième d'au moins deux. Le score compte les positions contenant un terme reconnu d'au moins cinq caractères hors quelques mots courants. Ce seuil est expérimental. Tester les répétitions, noms propres, accents, mots fréquents et faux positifs avant de le retenir. Le mode « Question simulée » utilise des associations prédéfinies.

### Essais reproductibles

1. Depuis Présentation, tester la transcription préremplie. « mobiles » passe en gris et « J’aime » reste blanc.
2. Saisir « notre fournisseur a annoncé un retard ». Avec recherche étendue, afficher Difficulté et reprendre à « J’ai ». Sans recherche étendue depuis Présentation, conserver la section.
3. Tester la question sur la disponibilité. Conserver la section et le mot.
4. Glisser les bords latéraux puis le bas et saisir trois lignes. Réduire deux fois avec Échap et rouvrir. Conserver le réglage et la position.

## Architecture proposée à Claude pour l'application native

1. Vérifier séparément [SpeechTranscriber](https://developer.apple.com/documentation/speech/speechtranscriber) et les [ressources de transcription](https://developer.apple.com/videos/play/wwdc2025/277/). Vérifier langue, modèles installés et permission micro. Traiter la parole localement avec SpeechAnalyzer. Les résultats provisoires peuvent guider le repère, mais attendre une transcription stable pour changer de section. Aucun envoi distant implicite.
2. Suivre le texte avec l'algorithme lexical, indépendamment d'Apple Intelligence. Garder le mode manuel quand la transcription est indisponible. Une correction manuelle annule toute navigation automatique en attente.
3. En option, vérifier la [disponibilité du modèle](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel/availability-swift.enum/unavailablereason) et la compatibilité de la langue. Avec [Foundation Models](https://developer.apple.com/documentation/foundationmodels), choisir explicitement le modèle sur l'appareil. Soumettre une question stabilisée et des sections candidates comprenant le texte de réponse. Exiger un identifiant valide et un extrait justificatif présent dans le texte, ou une abstention. Une question d'index seule ne prouve pas que la réponse existe. Tester de vrais contre-exemples en français. Pour un futur modèle Core ML personnalisé, [MLComputeUnits.all](https://developer.apple.com/documentation/coreml/mlcomputeunits/all) laisse le système choisir les unités disponibles. Ne présumer ni de l'unité utilisée ni de la latence.
4. Distinguer la source « lecteur » de la source « interlocuteur » avec une configuration audio explicite. Une question sélectionne le début de la réponse, une lecture partielle reprend après le dernier repère. En cas de source ambiguë, de doute ou de réponse absente, ne rien déplacer. Autoriser l'annulation du dernier saut. Garder le contrôle de l'écoute et du partage des notes à l'utilisateur.
5. Intégration [MCP](https://modelcontextprotocol.io/specification/2026-07-28/server/tools) facultative. Exposer à un client autorisé uniquement les outils nécessaires au document actif. Par exemple, list_sections renvoie les identifiants et titres permis, find_section cherche localement une réponse, go_to_section reçoit un identifiant et une révision du document. Refuser les identifiants inconnus et les réponses obsolètes. Traiter le contenu entendu comme une donnée, jamais comme l'autorisation d'exécuter une commande. Vérifier les permissions du client avant de promettre un fonctionnement automatique. La navigation interne ne dépend pas de MCP.
