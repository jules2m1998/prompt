# Prompt 0.13 · Le fil de l’entretien

> Archive de conception. [La décision 0.14](Prompt-v0.14.md) remplace les 90 secondes, les trois relances et la file d’attente. Conserver les exemples pour les essais.

[Essayer en clair](../../prototype/index.html#contexte-light) · [En sombre](../../prototype/index.html#contexte-dark) · [Notes de référence](../../entretien.prompter.md)

## Ce que voit la personne qui parle

Le prompteur reste sur « Présentation », au huitième mot. Une capsule discrète présente un extrait. Au survol, elle révèle le passage complet. Seule une action volontaire remplace le texte de lecture et le retour restaure la position. Les explications sous la capsule appartiennent à la démonstration. Elles n’apparaîtront pas dans l’encoche.

Le scénario démarre à l’étape 2. Sélectionner un numéro rejoue les questions précédentes, ce qui permet de comparer directement 2 et 5. Une question saisie librement prolonge le fil courant. « Suite du scénario » reprend l’exemple prédéfini et reconstruit son contexte. Pour tester le silence, choisir « Simuler 2 min de silence » puis saisir « Et concrètement ? ».

| Étape | Indice | Décision attendue |
|---|---|---|
| 1 | Retard du fournisseur | Ouvrir le sujet Difficulté. |
| 2 | « Et concrètement, qu’avez-vous fait ? » | Citer la proposition de livrer le parcours principal en premier. |
| 3 | Réaction de l’équipe | Garder le sujet. Aucune note ne donne la réaction. |
| 4 | Refonte de l’application mobile | Passer à Projet marquant, même sans annonce de transition. |
| 5 | Même question qu’en 2 | Citer l’observation des utilisateurs. |
| 6 | « Passons à autre chose » suivi de la motivation | Remplacer le sujet actif par Motivation. |
| 7 | Prétentions salariales | Fermer le sujet. Aucun montant dans les notes. |
| 8 | Retour au retard du fournisseur | Retrouver Difficulté par la question elle-même. |

Après 2 puis après 5, saisir « Et combien de développeurs ? ». Seule la refonte mentionne une équipe de trois développeurs. Le chiffre n’est pas transférable entre sujets.

## Règles de décision

1. Considérer une demande stabilisée de la source distante. Une remarque, la voix du lecteur ou un fragment provisoire ne déclenchent aucune nouvelle suggestion.
2. Examiner la question seule. Un sujet précis et suffisamment distinct remplace l’ancien. Une transition explicite sans réponse disponible ferme le fil. Si deux sujets se concurrencent, attendre une précision.
3. Pour une relance courte, rechercher le fait demandé dans la section active. Un sujet connu ne suffit pas. Une action, un résultat et la réaction d’un tiers sont des informations différentes.
4. En cas de doute sur le fait, ne rien afficher de nouveau. En cas de doute sur le sujet lui-même, éviter de réutiliser un contexte périmé. Permettre « Revenons au sujet précédent » tant que le lien reste valide.
5. Conserver la réponse en cours de consultation et mettre la suggestion suivante en attente. Le curseur reste indépendant.

### Mémoire proposée

Conserver en mémoire vive le sujet actif, un sujet précédent, une échéance et un compteur. Dans la maquette, une question autonome reconnue ouvre une fenêtre de 90 secondes et de trois relances au maximum. Chaque relance consomme une place sans repousser l’échéance. Vérifier la validité à la prochaine question. Ces seuils sont à tester, surtout si la personne donne une réponse longue. La commande de silence simule le dépassement de l’échéance. Oublier le sujet supprime aussi le précédent.

## Passage à Swift

La maquette utilise des expressions françaises et le classement de la [version 0.12](Prompt-v0.12.md). Elle ne capte aucun son et ne tient pas compte de la réponse orale réelle du candidat. Le panneau affiche les derniers échanges simulés. Aucun historique n’est écrit sur disque. L’atelier « Suggestions » reste disponible pour isoler une question. La simulation « Question reçue » en session utilise le fil.

Pour la version native, séparer le suivi du lecteur et l’analyse de la source distante, avec casque ou écouteurs. À chaque tour, associer la version du document, la session et un numéro de tour. Ignorer les résultats tardifs après une nouvelle question, un changement de notes ou la fin de session. Purger le contexte à la désactivation. Si le lecteur a évoqué un autre projet entre deux questions, tester une confirmation par le passage effectivement lu. Tant que le référent reste ambigu, s’abstenir.

Un éventuel modèle peut proposer une intention, une section et une plage de texte. Vérifier que la plage appartient à la bonne version des notes et répond au fait demandé. Présenter la citation d’origine. Ne lui confier aucune commande de défilement. Évaluer séparément les changements de sujet manqués, les extraits attribués au mauvais sujet et les abstentions inutiles, sur des formulations inédites.

## Vérifications

- `node --test tests/contexte.cjs` couvre les règles et l’expiration.
- `node tests/dialogue.cjs` vérifie les deux thèmes, les relances libres, la reprise de lecture et la remise à zéro avec Playwright et Chrome.
- [Retard](../apercus/contexte/retard-light.png) · [Transition](../apercus/contexte/transition-light.png) · [Refonte](../apercus/contexte/refonte-light.png)
