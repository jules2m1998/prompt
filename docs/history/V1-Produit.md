# Prompt V1 · Produit et design

## Périmètre retenu

Une personne sur Mac prépare un discours et le suit près de la caméra. En appel, elle peut consulter une réponse tirée de ses propres notes sans perdre son fil. Swift, SwiftUI et AppKit. Un seul éditeur visuel. Identité S3, le colibri à l’encre. Traitement local, sans compte. Les boutons de simulation, mentions techniques et menus de scénarios de la maquette restent hors du produit.

Les choix de réglages 0.18, de persistance, de raccourcis et de comportement multi-écran ci-dessous sont des propositions par défaut pour démarrer. Ils n’ont pas fait l’objet d’une validation individuelle par le propriétaire. Isoler les valeurs modifiables. L’interface de référence est française. Externaliser les chaînes pour permettre une localisation anglaise ultérieure.

## Parcours primordial

1. [Première ouverture](../../prototype/index.html#bienvenue-auto). Un clic sur l’exemple ouvre la lecture en pause. Autres choix, coller un texte ordinaire ou ouvrir un fichier. Aucun modèle requis. Ne pas recréer la fausse fenêtre DMG ou la diapositive de démonstration. Aux ouvertures suivantes, afficher la bibliothèque. Exemple accessible dans Aide.
2. [Bibliothèque](../../prototype/index.html#bibliotheque-light). Liste ou cartes, récents, favoris, dossiers logiques, recherche dans les titres et le texte, nouveau document à partir d’une page blanche ou d’un modèle. Montrer la session en pause et une reprise directe.
3. [Édition](../../prototype/index.html#reperes-light). Titre puis sections ordonnées avec titre, corps, questions facultatives et aperçu facultatif. Gras, italique, soulignement sur sélection, annulation et rétablissement. Ajouter respiration de 0,5, 1 ou 2 secondes, indication courte et accentuation. Repères colorés dans l’éditeur. Aucune syntaxe à saisir. Préserver identifiants et styles au déplacement. Répéter la section et revenir à l’édition. Voir [grammaire](../Format.md).
4. [Session](../../prototype/index.html#activation-light). Choisir la section et la lecture manuelle par défaut, automatique ou vocale. Suggestions facultatives, initialement coupées. Séparer ces choix ponctuels des réglages permanents. En partage, conseiller la fenêtre de présentation seule avec un lien vers une explication. Ne pas imposer l’assistant au premier essai.
5. [Lecture B](../../prototype/index.html#repetition-dark). Déployer l’encoche sans voler le focus. Petits angles supérieurs concaves, fond noir, colibri discret, onde monochrome, compteur. Texte passé gris, texte à venir blanc, mots à accentuer ambre. Indications et pauses monochromes, jamais prononcées. La lecture automatique respecte les pauses. La lecture vocale attend la voix. Les commandes se découvrent au survol ou au focus. La molette et les flèches gardent la priorité. Fin de section en pause, section suivante sur action explicite.
6. [Suggestion](../../prototype/index.html#suggestions-light). Préparer un aperçu à l’ouverture ou à l’édition. Préférer l’aperçu de l’auteur, sinon une courte citation fidèle. Deux lignes au plus, « Suggestion » sans symbole de modèle. Survol ou focus pour lire, clic pour épingler. Afficher l’extrait source complet. Un transfert volontaire mémorise document, révision, section et mot. « Reprendre » les restaure en pause. Une proposition ne modifie jamais directement la lecture. Pas de file d’attente.
7. Terminer ferme les panneaux, libère les deux sources et efface la conversation. Permettre de revenir au document. Ne jamais écrire les échanges dans les notes.

## Réglages 0.18

[Clair](../../prototype/index.html#reglages-light) · [Sombre](../../prototype/index.html#reglages-dark) · [Exemple personnalisé](../apercus/reglages/options-dark.png)

Une seule fenêtre. Exemple fictif près de la caméra sur le paysage correspondant à l’apparence. Prévisualisation proportionnelle à échelle réduite, sans lancer de session. Lecture, pause et retour au début indépendants. Les changements de largeur et de police recomposent les lignes autour du mot courant. Le débit n’agit que sur la lecture automatique et l’exemple.

| Contrôle | Valeur initiale | Plage proposée |
|---|---|---|
| Taille du texte | 23 pt | 17 à 32 pt |
| Largeur centrée | 580 pt | 350 à 940 pt, bornée par l’écran |
| Lignes visibles | 4 | 1 à 12 selon la hauteur disponible |
| Vitesse automatique | 140 mots/min | 70 à 220, par 5 |

« Plus d’options » regroupe police système ou avec empattements, apparence système ou claire ou sombre, réduction des animations. Respecter la préférence d’accessibilité du système même si la case est décochée. Aucun choix technique de moteur. Appliquer immédiatement, sauvegarder localement dans l’app native. « Terminé » et fermeture conservent les modifications. « Valeurs par défaut » restaure les sept préférences sans toucher aux documents ou autorisations. Les poignées de lecture ajustent la session courante, les réglages fixent les valeurs communes.

## Identité et accessibilité

- [Source de l’icône](../../identite/Prompt/README.md), [paysage clair](../../prototype/aube.png), [paysage sombre](../../prototype/nuit.png). Reprendre les couches et le colibri S3. Conserver le noir du panneau quel que soit le thème.
- Papier clair #FFFDF9 ou surface sombre #22211F. Texte #241F1B ou #FBF7EF. Actions principales #C2381B ou #FF8363. Lecture sur noir, passé #84848B, accents #FFCA84. Police système pour les commandes, empattements réservés aux grands titres et à la lecture sur demande.
- Contrastes à mesurer sur Mac. Chaque action accessible au clavier et nommée pour VoiceOver. Ne pas lire à voix haute chaque progression automatiquement. Signaler les accents aussi par la graisse. Préserver la sélection de texte et l’indicateur de focus. Avec réduction des animations, transitions instantanées et déplacement minimal pour garder le mot visible.
- Trois états visibles du panneau, lecture, compact, encoche seule. Le masquage de confidentialité est un état distinct, sans aucun repère privé. Conserver le centre horizontal et limiter le mouvement à une transition courte. Aucun changement automatique de fenêtre active.

## Hors V1

iOS, ChatGPT, Claude comme service, MCP, résumés historiques, archive d’appel, identification individuelle des voix, haut-parleurs avec annulation d’écho, file de suggestions, coaching de répétition, import Word ou PDF, synchronisation propriétaire, boutique et achats. Aucune promesse de protection sur le bureau entier. Le nom commercial et la distribution publique restent à vérifier avant publication.
