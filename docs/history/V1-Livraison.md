# Architecture et livraison de Prompt

## Séparation des responsabilités

SwiftUI pour les fenêtres de gestion et préférences. AppKit pour le panneau, le texte attribué et les intégrations Mac. Noyau Swift sans vues, horloge injectable et sources fictives pour les tests. Préférer une application simple avec des composants testables à une multiplication de cibles.

| Composant | Responsabilité |
|---|---|
| Document et dépôt | Identité du fichier, révision, sections, chaînes originales, styles, indications, questions, aperçus, brouillons et conflits |
| Session de lecture | Copie figée, section, mot suivant, mode, pause, dimensions et point de retour. Seul composant autorisé à déplacer le curseur |
| Présentation | Bibliothèque, éditeur, réglages avec curseur d’exemple indépendant, panneau flottant et menu |
| Sources | Autorisations, langue, route de sortie, micro et audio distant identifiés séparément, horloge monotone, annulation |
| Alignement | Mots normalisés associés à leurs indices d’origine. Une omission courte peut avancer le curseur. Une reformulation lointaine ne suffit pas |
| Recherche locale | Candidats du document, fenêtre des deux voix en mémoire, choix d’un identifiant ou abstention, validation de la citation |
| Confidentialité | Annulation et suppression des données transitoires, masquage, absence de journalisation des notes ou de l’appel |

Traiter chaque résultat asynchrone avec identifiant de session, révision et numéro de requête. Un geste manuel invalide tout alignement en vol. Un changement de tour, une interruption des sources, une expiration de contexte ou une fermeture invalide les résultats périmés. La position de lecture et le contexte de conversation sont indépendants.

## Ordre de travail et conditions de passage

### Lot 1 · Lecteur utilisable

Créer ou reprendre le projet Swift. Documenter la version minimale retenue après vérification des API disponibles. Isoler les fonctions facultatives selon les capacités de l’appareil. Ouvrir l’exemple, afficher les notes dans le panneau, faire avancer, reculer, réduire, masquer, reprendre puis terminer. Préparer la compilation et les tests reproductibles. Aucun accès audio.

**Réception** — premier essai en un clic, panneau utilisable sur un écran sans encoche, une autre application conserve le focus, le mot survit au masquage. Vérifier aussi les refus de superposition sur plein écran. Documenter les limites par configuration.

### Lot 2 · Création et sauvegarde

Implémenter [le format](../Format.md), la bibliothèque, le texte libre, l’éditeur visuel et le retour depuis la répétition. Tester la sauvegarde et les erreurs décrites dans [Mac](V1-Mac.md). Conserver la prise en charge des fichiers historiques.

**Réception** — créer, styliser, réordonner, enregistrer, fermer et rouvrir sans perte. Sur un identifiant dupliqué, indiquer la ligne et préserver la dernière version valide. Simuler une modification concurrente, une panne d’écriture et la récupération du brouillon.

### Lot 3 · Réglages et lecture automatique

Porter [les réglages](V1-Produit.md), le menu, les dimensions, les raccourcis et les états de session. Respecter taille système, contraste, navigation clavier et réduction des animations. Le panneau s’adapte à la zone utile.

**Réception** — garder le lecteur au mot 8. Faire défiler l’aperçu indépendamment. Choisir 28 pt, 710 pt, 3 lignes et 185 mots/min, changer la police puis vérifier la lecture au mot 8. Réouvrir et contrôler la persistance. Restaurer les valeurs initiales. Tester le changement d’écran et la sortie de veille.

### Lot 4 · Suivi vocal indépendant

Évaluer la transcription locale et les ressources françaises sur la cible. Réutiliser [les scénarios de suivi](Prompt-v0.11.md). Alignement lexical tolérant aux omissions, reprises et hésitations. Aucun besoin du modèle de suggestions. Le mode manuel reste disponible.

**Réception** — sur l’exemple, vérifier le passage à 18 mots après omissions, l’absence de saut après répétition ou intervention distante et la conservation du curseur en cas de perte du micro. Tester les permissions refusées et le fonctionnement sans réseau après préparation des ressources.

### Lot 5 · Suggestions

Commencer par [l’essai sur texte](Essai-local.md) et ses [14 cas](../../tests/conversation-v1.json). Ensuite seulement connecter les sources distinctes. Appliquer [la règle des dix minutes](Prompt-v0.14.md) et [les activations progressives](Prompt-v0.16.md). Le seul réglage utilisateur est « Suggestions ». Un fichier sans questions préparées reste utilisable, la recherche exploite aussi le corps des notes. La limitation de la maquette aux questions renseignées n’est pas une contrainte native.

**Réception** — vérifier la même relance sur deux sujets, les limites 599 et 600 secondes même pendant un silence, la quatrième relance, les questions hors document, un refus, un casque débranché et un résultat tardif. Tester qu’une question du lecteur ne déclenche rien. Contrôler la destruction du contexte à l’arrêt et la restitution exacte du texte source. Évaluer précision, abstentions et délai sur appareils réels avant de proposer la fonctionnalité dans une version de test. Chaque session démarre avec les suggestions coupées.

### Lot 6 · Revue de livraison

Passer le [protocole natif](Validation-macOS.md), dont le [partage sur deux appareils](Partage-integral.md). Vérifier la reprise après erreur et l’absence de données d’appel sur disque. Fournir une procédure de construction et de lancement locale. Préparer la stratégie de signature et de distribution sans publier l’application. Consigner les tests bloqués par l’absence de matériel, de droits ou de résultats du laboratoire.

## Compte rendu à maintenir par Claude

Pour chaque lot, renseigner le build, le Mac et la version système, la commande reproductible, les résultats observés, les anomalies, les limites et la prochaine action. Distinguer « testé sur Mac », « testé sur données simulées », « échoué » et « non testé ». Aucun résultat du laboratoire n’était présent dans le dossier de conception lors de cette transmission. Le partage intégral reste une étude séparée. Une capture locale réussie ne valide aucune réunion.
