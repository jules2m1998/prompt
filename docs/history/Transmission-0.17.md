> Archive 0.17. Pour la mission actuelle, consulter [CLAUDE.md](../../CLAUDE.md).

# Prompt — Transmission pour l’implémentation macOS

[Partage intégral sur Mac · faisabilité et protocole à deux appareils](Partage-integral.md)

**Visioconférence 0.17** — [Vue comparative](../../visio.html#fenetre-light-question) · [Bureau entier](../../visio.html#bureau-dark-question) · [Consignes et limites](Prompt-v0.17.md)

**Activation audio 0.16** — [Décisions proposées](Prompt-v0.16.md) · [Activer les fonctions](../../prototype/index.html#activation-light) · [Modèle indisponible](../../prototype/index.html#indisponible-dark)

**Parcours proposé 0.15** — [Première utilisation](Prompt-v0.15.md) · [Essayer en clair](../../prototype/index.html#installation-light) · [En sombre](../../prototype/index.html#installation-dark)

**Décision 0.14 · V1 macOS** — [Document actif et dix minutes glissantes](Prompt-v0.14.md). Seul le document fournit les réponses. Les deux voix transcrites servent à comprendre la question. Aucun résumé historique, aucun réglage de mémoire. Cette décision prévaut sur les règles de la maquette 0.13.

**Prochaine étape pour Claude** — [Essai Swift sur transcriptions fictives](Essai-local.md) avec le [jeu de cas](../../tests/conversation-v1.json). Résultats sur Mac à mesurer.

## Historique des maquettes

[Fil de l’entretien 0.13](Prompt-v0.13.md) · [Essayer les relances en clair](../../prototype/index.html#contexte-light) · [En sombre](../../prototype/index.html#contexte-dark)

[Suggestions 0.12](Prompt-v0.12.md) · [Essayer une question reformulée](../../prototype/index.html#suggestions-light)

**Décision 0.11** · Éditeur en couleur et lecture minimaliste B. [Spécification du suivi vocal](Prompt-v0.11.md) · [Simulation interactive](../../prototype/index.html#suivi-light)

[Comparer les deux styles de lecture](../../styles.html) · [Consignes de présentation](Styles-lecture.md)

[Repères de prise de parole 0.10](Prompt-v0.10.md) · [Essayer les repères](../../prototype/index.html#reperes-light) · [Répéter](../../prototype/index.html#repetition-dark)

## Périmètre

**Décision validée.** Développer en Swift avec SwiftUI et AppKit, y compris un moteur en Swift indépendant des vues. Conserver [la bibliothèque 0.8](Prompt-v0.8.md) avec [un seul éditeur visuel 0.9](Prompt-v0.9.md). La source Markdown est réservée aux fichiers externes. Supprimer toute commande d’édition du code dans l’application.

Le dossier contient une maquette web et des décisions de produit. Le propriétaire réserve l’implémentation native à Claude. Le premier produit est une application Mac. Le nom retenu est **Prompt**. Utiliser [Prompt.icon](../../identite/Prompt/Prompt.icon), le colibri à l’encre S3. Voir [les consignes d’identité](../../identite/Prompt/README.md). Garder iOS pour une étude ultérieure. La priorité est de conserver la position du lecteur lorsqu’une personne intervient.

Pour les écrans, consulter [la revue comparative](../../comparaison.html), [la proposition graphique 0.7](Prompt-v0.7.md), [les parcours et arbitrages](Prompter-v0.6.md), [le format](../Format.md) et [le protocole de validation](Validation-macOS.md). Les fichiers 0.1 à 0.5 documentent l’évolution. Les décisions explicites plus récentes priment. En particulier, ne pas reprendre les anciens sauts automatiques sur question.

## Limites à préserver

- Afficher le texte original de l’auteur. Une suggestion peut proposer un extrait existant ou s’abstenir. Aucune réponse improvisée.
- Le curseur de lecture appartient au lecteur. Le moteur de suggestions n’a aucun droit d’écriture sur ce curseur. Le transfert au premier plan est un geste explicite et réversible.
- L’utilisateur lit près de la caméra sur une surface noire identique dans les deux thèmes. Les autres fenêtres suivent l’apparence système par défaut. Garder l’interface de lecture libre de tout marquage technique. Décrire clairement les sources, permissions et éventuels traitements externes dans la configuration.
- Micro et audio distant doivent conserver des identités de source distinctes. Prévoir l’arrêt indépendant de l’analyse distante. En appel à deux sources, exiger un casque ou des écouteurs. Si la sortie devient incertaine, maintenir le contrôle manuel.
- Aucune dépendance à un compte pour les notes et la lecture locale. Pas d’envoi automatique de notes ou de conversations. La demande originelle de connexion à ChatGPT est une extension facultative, après validation des fonctions locales. MCP n’est pas une condition de la navigation interne.
- Ne pas promettre de masquer les notes en partage du bureau entier. Tester la vue reçue sur une autre machine. Le bouton de simulation de la maquette n’est pas une protection.
- Les simulations du bureau, de la diapositive, de l’horloge, du micro et de la barre du bas servent à évaluer le design. Ne pas les reproduire comme commandes du produit final.

## Architecture proposée, à adapter au dépôt natif

| Composant | État et responsabilité |
|---|---|
| Document | Identifiant, révision, sections ordonnées, texte, questions, aperçus et positions de mots |
| Bibliothèque | Références aux fichiers, favoris, ouvertures récentes, brouillons et erreurs de sauvegarde |
| Session | Copie de lecture, point de départ, mot courant, pause, débit, dimensions, point de retour |
| Sources audio | Autorisations et flux séparés identifiés, horodatés et annulables |
| Alignement | Transcription du lecteur vers une proposition de position locale |
| Contexte | Transcriptions en mémoire vive, horodatées par source, purge continue à dix minutes, sans résumé |
| Recherche | Question distante et contexte récent vers un passage du seul document actif ou abstention |
| Suggestions | Repliée, consultée ou épinglée. Pas de file d’attente en V1 |
| Présentation | Fenêtre de bibliothèque, panneau flottant, menu, réglages et accessibilité |

Utiliser des événements associés à la session et à la révision. Une intervention manuelle invalide les alignements déjà calculés. Une nouvelle question invalide les résultats tardifs de l’ancienne. Le début d’une nouvelle session ne doit pas hériter des autorisations fonctionnelles ou des résultats de la précédente. Préserver une réponse en consultation et ignorer les suggestions concurrentes en V1. À la fin de la session, arrêter les tâches et rendre toutes les ressources audio.

## Ordre proposé

1. Évaluer le modèle local sur les échanges fictifs avant de brancher le micro. Tester séparément le panneau plein écran, les sources audio et la capture. Rapporter versions, limitations et conditions de reproduction.
2. Livrer le noyau manuel. Fichiers, bibliothèque locale, éditeur, export, lecture sous la caméra, molette, raccourcis, réglages, thèmes, barre des menus, restauration et fin de session.
3. Ajouter le suivi de parole local. Comparer les résultats sur corpus francophone et conserver un mode manuel si les ressources sont absentes.
4. Ajouter la deuxième source et les suggestions. Préparer les aperçus avant l’appel. Tester ambiguïté, abstention, paroles simultanées et révocation des accès.
5. Étudier les options externes et les plateformes supplémentaires seulement après validation de l’usage principal.

## Traces utiles

Le document de référence est [entretien.prompt.md](../../entretien.prompt.md). Conserver les anciens fichiers `.prompter.md` lisibles. [Les tests du format](../../tests/format.cjs) et [les scénarios de la maquette](../../tests/parcours.cjs) servent de base aux futurs tests natifs. Les captures de [docs/apercus/v13](../apercus/v13) montrent les états attendus. Les tests web ne valident pas AppKit, Speech, ScreenCaptureKit ou le modèle local.

## Questions produit ouvertes

- Quelle version minimale de macOS permet d’atteindre les critères de lecture sans exclure inutilement le mode manuel ?
- La bibliothèque doit-elle indexer les fichiers choisis ou copier les documents dans un dossier géré par l’application ? Proposition actuelle — conserver les fichiers de l’utilisateur comme référence.
- Faut-il restaurer la dernière position après avoir quitté l’application ? Proposition initiale — conserver la position lors d’une pause, la supprimer lors d’un arrêt explicite.
- À quel niveau de confiance faut-il s’abstenir ? Utiliser le protocole de mesure avant de fixer le seuil de production.
- Le nom et le symbole doivent encore être testés. Aucune disponibilité commerciale ou juridique n’a été vérifiée.
