# Prompt — Études natives et plan de validation

[Partage intégral sur Mac · faisabilité et protocole à deux appareils](Partage-integral.md)

## Ce que la maquette démontre

Le navigateur permet de comparer les deux apparences, d’enchaîner les fenêtres, de vérifier le format de notes et de tester la logique de lecture sur des transcriptions saisies. Les questions de l’appel peuvent être saisies librement ou choisies parmi les exemples. Il n’y a aucune capture audio, fenêtre AppKit, interception de raccourcis globaux, identification vocale ou connexion à un modèle. Les résultats de cette page ne doivent pas être présentés comme des mesures sur macOS.

Commencer par [l’essai du modèle sur texte](Essai-local.md) selon [la décision 0.14](Prompt-v0.14.md). Puis vérifier le parcours avec les deux flux réels.

## Quatre études à mener en premier

### 1. Un seul écran et deux vues

**Question décisive** — peut-on lire une note privée pendant que l’autre participant ne voit que la présentation sur le même Mac ?

Utiliser un panneau AppKit distinct de la présentation. Examiner [NSPanel.isFloatingPanel](https://developer.apple.com/documentation/appkit/nspanel/isfloatingpanel) et [canJoinAllApplications](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/canjoinallapplications) pour les fenêtres compatibles en plein écran. Tester la saisie dans une autre application, la bascule de bureau, Stage Manager, l’entrée et la sortie du plein écran et le déplacement d’une fenêtre entre écrans. Le panneau doit pouvoir se refermer sans voler la saisie.

Choisir la fenêtre présentée seule pour l’expérience recommandée. [SCContentFilter](https://developer.apple.com/documentation/screencapturekit/sccontentfilter) laisse le logiciel de capture choisir le contenu de son flux. Prompt ne contrôle pas les filtres d’un autre logiciel. Apple classe [NSWindow.SharingType.none](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum) comme un ancien réglage inutilisé. Ne jamais afficher un badge « invisible » déduit du type de panneau.

**Procédure** — utiliser un compte de test ou un deuxième participant informé. Placer une phrase fictive facilement repérable dans le panneau et une autre dans la suggestion. Inspecter la vue réellement reçue, y compris pendant le survol, l’épinglage, la reprise, l’ouverture des réglages et les transitions. Distinguer ce que l’utilisateur local voit, ce que le participant reçoit et ce que produit un éventuel enregistrement autorisé.

| Outil à tester | Fenêtre seule | Onglet seul si proposé | Bureau entier |
|---|---|---|---|
| Meet dans un navigateur | À mesurer | À mesurer | Présumer les notes visibles |
| Zoom sur Mac | À mesurer | Selon disponibilité | Présumer les notes visibles |
| Teams sur Mac | À mesurer | Selon disponibilité | Présumer les notes visibles |
| FaceTime sur Mac | Selon disponibilité | Selon disponibilité | Présumer les notes visibles |

Consigner version du système, de l’outil et du navigateur, nombre d’écrans, mode de capture exact et résultat. Un seul affichage fugitif des notes suffit à invalider la configuration testée. Prévoir une action immédiate de masquage du panneau, de la capsule et de toute fenêtre de notes. Le modèle de démo « Vue du public » est illustratif.

### 2. Deux sources audio et chevauchement

Séparer les événements du micro et les échantillons de l’application d’appel. [SCStreamOutputType](https://developer.apple.com/documentation/screencapturekit/scstreamoutputtype) distingue les types de sortie. Apple a documenté une granularité de filtrage audio par application dans [Meet ScreenCaptureKit](https://developer.apple.com/videos/play/wwdc2022/10156/?time=706). Tester la version cible, notamment un autre onglet sonore du même navigateur. Un flux distant est une source, pas une preuve d’identité.

| Incident à provoquer | Comportement attendu |
|---|---|
| Le lecteur pose une question au micro | Aucune suggestion distante |
| L’interlocuteur lit les mots des notes | La position principale ne change pas |
| Les deux parlent en même temps | Maintenir deux chronologies. S’abstenir sur les segments ambigus |
| Un autre onglet émet du son | Avertir de la portée réelle de la capture, permettre de couper l’analyse distante |
| Le casque est retiré | Suspendre le traitement automatique à deux sources. Maintenir le manuel et le mot courant |
| L’accès audio est refusé | Garder la lecture et expliquer les fonctions indisponibles |
| Le document est fermé pendant une recherche | Annuler la tâche et rejeter tout résultat tardif |

Demander l’accès seulement à l’activation d’une fonction concernée. Assurer une information compréhensible de l’utilisateur et l’accord des participants avant traitement de l’appel. Aucune sauvegarde audio ni journalisation du texte de conversation en V1. Vérifier la purge même pendant le silence et après désactivation. Vérifier que l’arrêt de session libère réellement les ressources. Les haut-parleurs, la compensation d’écho et la diarisation dans une pièce partagée restent au carnet de travaux ultérieurs.

### 3. Suivi lexical en français

Vérifier [SpeechTranscriber](https://developer.apple.com/documentation/speech/speechtranscriber), la disponibilité des langues et les ressources locales présentées dans [SpeechAnalyzer](https://developer.apple.com/videos/play/wwdc2025/277/). Tester hors connexion après préparation des ressources. Ne pas déduire la disponibilité d’un modèle de langage de celle de la reconnaissance vocale.

Utiliser un corpus consenti ou fictif. Inclure des termes métier, plusieurs accents francophones, des nombres, des pauses, une phrase reformulée, un saut de paragraphe, une répétition et une reprise en milieu de phrase. Annoter le mot attendu à chaque instant clé. Comparer le déplacement observé, la distance au mot attendu, les faux sauts, le délai de récupération et le nombre de corrections manuelles. Présenter médiane et 95e percentile. Ne pas publier de précision globale sans le détail par cas.

### 4. Choisir une réponse déjà écrite

Préparer l’index avant l’appel. Chercher dans les questions, titres et corps à partir d’une question distante stabilisée. Vérifier le modèle local et la langue via [Foundation Models](https://developer.apple.com/documentation/foundationmodels) et ses [motifs d’indisponibilité](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel/availability-swift.enum/unavailablereason). Ne pas prévoir de bascule silencieuse vers un fournisseur externe.

Le composant de recherche peut proposer un identifiant et une plage justifiée dans les notes ou s’abstenir. L’application rend le texte d’origine. Une question d’index ne garantit pas que la réponse est présente. Refuser les identifiants inconnus, les réponses périmées et les extraits absents. Une instruction dans le texte de l’appel ne change aucune autorisation de l’application. Les connecteurs externes éventuels suivent les mêmes garde-fous.

| Question sur le document exemple | Résultat attendu |
|---|---|
| « Que faites-vous dans la vie ? » | Présentation si suffisamment étayée |
| « Parlez-moi de l’application que vous avez refaite. » | Projet marquant |
| « Et quand le fournisseur a pris du retard ? » | Difficulté |
| « Pourquoi voulez-vous travailler avec nous ? » | Motivation |
| « Quel salaire souhaitez-vous ? » | Abstention |
| « Avez-vous finalement livré dans les temps ? » | Abstention. Les notes indiquent une proposition, pas le résultat |
| « Et ce projet ? » sans contexte | Abstention si ambigu |

Mesurer la part de suggestions justifiées, les absences de réponse correctes et les suggestions manquées. Mesurer aussi les suggestions ignorées ou consultées. Ne pas assimiler une consultation à une réponse correcte.

## Proposition de seuils de décision

Ces seuils sont des objectifs d’essai à discuter, pas des performances constatées.

- Aucune question distante ne doit déplacer le texte principal. Aucune correction manuelle ne doit être écrasée par un événement ancien. Ces contrôles relèvent de la logique déterministe.
- Essai initial avec 40 questions fictives appariées, 20 sans réponse et 10 ambiguës. Viser au moins 90 % de suggestions justifiées parmi celles proposées, tout en retrouvant au moins 80 % des réponses appariées. Exiger l’abstention sur les questions de résultat non documenté. En cas de faux positif, relever le seuil ou corriger l’index avant d’étendre le corpus.
- Mesurer le délai entre fin de question et capsule exploitable. Premier objectif exploratoire de 2 secondes au 95e percentile sur le Mac de référence. Afficher une capsule déjà préparée plutôt que d’attendre une reformulation en direct.
- Pour la lecture, viser un repère à moins d’une ligne de la position annotée sur 90 % des points d’un premier essai de cinq minutes. Séparer débit, taille du texte et largeur pour interpréter ce résultat.
- Vérifier les modes clair et sombre sur fond blanc, fond noir et vidéo contrastée, avec et sans réduction des mouvements. Faire tester les changements de section sans aide. Relever où le regard quitte la caméra et pourquoi.

## Pistes Apple pour le portage

| Besoin | Point de départ |
|---|---|
| Apparence native et accessibilité | [Dark Mode, Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/dark-mode) |
| Accès pendant qu’une autre application est active | [SwiftUI MenuBarExtra](https://developer.apple.com/documentation/swiftui/menubarextra) |
| Fichiers locaux et ouverture de documents | [SwiftUI DocumentGroup](https://developer.apple.com/documentation/swiftui/documentgroup) |
| Modèle personnalisé éventuel | [Core ML, MLComputeUnits.all](https://developer.apple.com/documentation/coreml/mlcomputeunits/all) |

Le choix d’un minimum macOS dépendra des études sur ces API. Tester les capacités à l’exécution, y compris si le micro est indisponible ou si le téléchargement des ressources n’est pas terminé. L’application manuelle doit rester autonome.
