# Prompt 0.8 · Bibliothèque et rédaction

## Décision technique

Claude développera la version Mac en Swift. SwiftUI pour la bibliothèque, les réglages et les contenus, AppKit pour les fenêtres et le panneau flottant. Garder le contrôle des animations et de la gestion du focus dans les composants Apple. Le moteur de document et de progression sera également en Swift, testable indépendamment des vues. Rust est réservé à un autre projet.

Les propositions suivantes sont à essayer dans la [revue interactive](../../comparaison.html). Elles complètent les [règles de lecture](Prompter-v0.6.md) et la [direction artistique](Prompt-v0.7.md).

## Deux façons de retrouver une note

- [Liste](../../prototype/index.html#bibliotheque-light). Par défaut, retrouver la session ou le document récent. Un clic sur le titre ouvre le brouillon. Le triangle ouvre la configuration.
- [Cartes](../../prototype/index.html#cartes-dark). Retrouver le document par les trois premières lignes de sa première section. Une session en pause reste accessible en haut. Conserver le filtre, la recherche et le tri lors du changement de vue.
- Le champ Dossier accepte un nom existant ou un nouveau nom. Garder le document dans la bibliothèque pour matérialiser le dossier. Effacer ce champ pour en sortir. Un dossier vide disparaît. Les dossiers sont à un seul niveau.

## Deux façons d’écrire

1. Dans [Nouveau](../../prototype/index.html#modeles-light), choisir une page blanche ou une copie indépendante des exemples Entretien, Présentation, Podcast et Réunion.
2. Dans [l’éditeur visuel](../../prototype/index.html#preparation-light), modifier le titre du document et celui de la section. Ajouter, déplacer ou retirer une section. Garder au moins une section et confirmer tout retrait. Le déplacement conserve son identifiant.
3. Rédiger le texte à lire. Les questions sont optionnelles, une par ligne. L’aperçu automatique prend le début du texte. Une correction manuelle devient prioritaire jusqu’au clic sur « Utiliser le début du texte ». Seules les sections avec questions peuvent déclencher une suggestion dans cette simulation.
4. Le bouton [Markdown](../../prototype/index.html#markdown-dark) ouvre le document complet dans le [format existant](../Format.md). Revenir au mode visuel sur la section portant le même identifiant, sinon sur la première. Une erreur de syntaxe laisse la source modifiable. L’aller-retour normalise les espaces et sérialise les identifiants.
5. « Configurer » ouvre la session sur la section choisie. « Garder dans la bibliothèque » conserve le brouillon dans cet onglet. « Exporter » produit un fichier durable. Les dossiers et favoris restent des métadonnées de bibliothèque, hors du fichier exporté.

## Points à valider pour la version native

La maquette web perd les données au rechargement. Pour la version Swift, prévoir la restauration des brouillons et la sauvegarde locale des dossiers et favoris. Prévenir avant de remplacer ou fermer un brouillon modifié. Tester la reprise sur une copie stable des notes en cours de lecture. Ne demander aucune autorisation audio pour préparer des textes.

Ces essais concernent la rédaction manuelle. La génération de questions, la transcription et l’entraînement à l’oral restent des sujets distincts.
