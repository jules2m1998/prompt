# Prompt · Conception macOS 0.18 · Transmission V1

**[Réglages interactifs](../../prototype/index.html#reglages-auto)** · [Clair](../../prototype/index.html#reglages-light) · [Sombre](../../prototype/index.html#reglages-dark) · [Aperçus](../apercus/reglages)

Pour lancer l’implémentation, ouvrir ce dossier dans Claude Code et lui donner [la consigne de démarrage](DEMARRER-CLAUDE.md). [CLAUDE.md](../../CLAUDE.md) fixe les priorités. Les documents [Produit](V1-Produit.md), [Intégration Mac](V1-Mac.md) et [Livraison](V1-Livraison.md) priment sur les anciennes maquettes.

Cliquer sur « Lire l’exemple » et ajuster le texte, la largeur, les lignes et le débit. Déplier « Plus d’options » pour la police, le thème et la réduction des animations. Les réglages de la maquette sont temporaires. Le test de référence est `node tests/reglages.cjs` avec Playwright et Chrome.

## Parcours et études

[Partage intégral sur Mac · faisabilité et protocole à deux appareils](Partage-integral.md)

**Visioconférence 0.17** — [Vue comparative](../../visio.html#fenetre-light-question) · [Bureau entier](../../visio.html#bureau-dark-question) · [Consignes et limites](Prompt-v0.17.md)

**Activation audio 0.16** — [Décisions proposées](Prompt-v0.16.md) · [Activer les fonctions](../../prototype/index.html#activation-light) · [Modèle indisponible](../../prototype/index.html#indisponible-dark)

**Parcours proposé 0.15** — [Première utilisation](Prompt-v0.15.md) · [Essayer en clair](../../prototype/index.html#installation-light) · [En sombre](../../prototype/index.html#installation-dark)

**Décision 0.14 · V1 macOS** — [Document actif et dix minutes glissantes](Prompt-v0.14.md). Seul le document fournit les réponses. Les deux voix transcrites servent à comprendre la question. Aucun résumé historique, aucun réglage de mémoire. Cette décision prévaut sur les règles de la maquette 0.13.

**Essai du lot 5** — [Essai Swift sur transcriptions fictives](Essai-local.md) avec le [jeu de cas](../../tests/conversation-v1.json). Résultats sur Mac à mesurer.

## Historique des maquettes

[Fil de l’entretien 0.13](Prompt-v0.13.md) · [Essayer les relances en clair](../../prototype/index.html#contexte-light) · [En sombre](../../prototype/index.html#contexte-dark)

[Suggestions 0.12](Prompt-v0.12.md) · [Essayer une question reformulée](../../prototype/index.html#suggestions-light)

**Décision 0.11** · Éditeur en couleur et lecture minimaliste B. [Spécification du suivi vocal](Prompt-v0.11.md) · [Simulation interactive](../../prototype/index.html#suivi-light)

[Comparer les deux styles de lecture](../../styles.html) · [Consignes de présentation](Styles-lecture.md)

[Repères de prise de parole 0.10](Prompt-v0.10.md) · [Essayer les repères](../../prototype/index.html#reperes-light) · [Répéter](../../prototype/index.html#repetition-dark)

Prompt place les notes d’une personne près de la caméra. Une question reçue peut révéler une réponse déjà préparée, sans interrompre le fil de lecture.

## Voir le produit

Le comparatif historique reste en 0.13. Son oubli après 90 secondes ou trois relances sert exclusivement à la démonstration historique.

1. Ouvrir [le comparatif clair et sombre](../../comparaison.html) dans un navigateur. Le bouton « Voir la version 0.12 » sur les écrans communs permet de comparer les deux directions graphiques. Les quatorze onglets donnent accès à vingt-huit captures agrandissables. Les flèches gauche et droite changent d’écran.
2. Ouvrir [la maquette interactive](../../prototype/index.html). Système est le thème initial. Le sélecteur dans la barre supérieure sert à la revue visuelle.
3. Choisir « Configurer la session », activer les suggestions, confirmer le casque et l’accord des participants, puis autoriser les deux sources simulées. Lancer, avancer de quelques mots et choisir « Question reçue ». Saisir « Comment avez-vous surmonté cet obstacle ? », puis « Tester ». Survoler la suggestion, la placer près de la caméra, puis reprendre. Le menu près de l’heure permet de terminer.
4. Pour tester ses propres notes, importer [le fichier exemple](../../entretien.prompt.md) ou choisir « Nouveau ». Exporter avant de quitter. Les changements de cet onglet sont temporaires.

La maquette se lance sans serveur, sans connexion, sans accès au micro ni aux autres applications. Garder les fichiers ensemble. Les captures montrent une présentation fictive. Les trois pastilles de fenêtre sont décoratives. Les raccourcis restent confinés à la page.

## Lire les décisions

- [Éditeur visuel unique 0.9](Prompt-v0.9.md)

- [Bibliothèque, éditeur et choix de Swift 0.8](Prompt-v0.8.md)

- [Parcours, design et arbitrages de la version 0.6](Prompter-v0.6.md)
- [Spécification du format de notes](../Format.md)
- [Études natives et plan de validation](Validation-macOS.md)
- [Dossier de transmission pour Claude](../../CLAUDE.md)
- [Direction artistique 0.7](Prompt-v0.7.md) et [icône retenue · S3, le colibri à l’encre](../../identite/Prompt/README.md)

Les versions 0.1 à 0.5 conservent l’historique des choix. Si des règles divergent, les documents ci-dessus décrivent le dernier état. La maquette n’est pas une réalisation native.

## Vérifier

Depuis la racine du projet, exécuter `node --test tests/{format,suivi,recherche,contexte,conversation-v1}.cjs` avec Node 22. Le scénario `node tests/parcours.cjs` demande aussi Playwright et Chrome accessibles localement. Avec `CAPTURE=1 node tests/parcours.cjs`, les images du comparatif sont régénérées dans `docs/apercus/v13/`. Les tests n’utilisent aucun compte.
