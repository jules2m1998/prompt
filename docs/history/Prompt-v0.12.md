# Prompt 0.12 · Retrouver une réponse préparée

> Archive de conception. Pour le contexte et les suggestions natives, appliquer [la décision 0.14](Prompt-v0.14.md). Les règles lexicales, les anciens délais et la file d’attente restent propres à la maquette.

[Essai clair](../../prototype/index.html#suggestions-light) · [Essai sombre](../../prototype/index.html#suggestions-dark) · [Les notes de départ](../../entretien.prompter.md)

## Démonstration

Le lecteur a déjà prononcé sept mots de la présentation. Pendant ce temps, l’interlocuteur demande comment il a réagi au retard du prestataire. La position reste à 8 sur 32. La section Difficulté contient la question « Comment avez-vous géré un imprévu ? ». Le texte de la réponse mentionne un fournisseur et un retard. Ces indices réunis permettent de proposer l’aperçu rédigé à l’avance.

![Exemple de recherche](../apercus/questions/light.png)

1. Saisir une autre formulation et appuyer sur Entrée. « Comparer les passages » donne accès aux candidats. Les rapprochements de vocabulaire sont visibles dans le simulateur uniquement.
2. Survoler la capsule pour consulter le texte de la section. Cliquer pour épingler. « Lire près de la caméra » enregistre la position initiale et affiche la réponse. « Reprendre » restitue le mot et la section. Ignorer une suggestion ne modifie pas la lecture.
3. Choisir « Résultat ». La proposition de livraison en deux temps ne démontre pas que la date a été tenue. Aucune réponse ne doit être inventée. Essayer « Deux sujets » ou « Salaire » pour observer deux autres motifs d’abstention.
4. Sélectionner « Ma voix » ou « Phrase en cours ». Aucun nouvel aperçu ne doit apparaître. Un aperçu existant reste disponible tant que la réponse est ouverte ou que la phrase demeure provisoire.
5. Pour ses propres notes, ouvrir ou importer un document depuis la bibliothèque. Renseigner au moins une question et sa réponse. Configurer les suggestions avec le casque confirmé. Dans la simulation d’appel, « Question reçue » accepte désormais une saisie libre. L’essai dédié utilise toujours les quatre sections de l’entretien fictif.

## Ce que fait la maquette

Le navigateur travaille sur une transcription saisie et une origine choisie manuellement. Aucun micro, service externe ou modèle de langage. La recherche locale utilise des règles de français écrites pour cette exploration.

- À l’ouverture du document, préparer l’index des sections pour lesquelles l’auteur a renseigné au moins une question. Conserver les questions séparées, le titre, le corps sans annotations et l’aperçu. L’aperçu ne participe pas à la sélection.
- Filtrer les entrées du lecteur, les segments provisoires et les remarques. Une interrogation ou une invitation comme « Parlez-moi… » peut lancer la recherche.
- Comparer des termes normalisés et des familles d’expressions. Le poids de la meilleure question préparée est supérieur à celui du titre et du corps. Les poids dans [recherche.js](../../prototype/recherche.js) sont des paramètres de prototype. Ce ne sont pas des probabilités.
- S’abstenir lorsque les indices sont faibles, que deux passages couvrent des sujets distincts de la demande ou que certaines informations demandées manquent. Les règles sur les résultats, les montants et les budgets restent partielles. Un sujet en commun ne prouve pas que la réponse est pertinente.
- Afficher le texte du document. La capsule garde l’aperçu personnalisé ou l’extrait automatique prévu dans le format. Les indications de jeu restent hors du texte de réponse. Une suggestion ouverte conserve la priorité, avec au plus une nouvelle suggestion en attente.

## Proposition pour la version Swift

Le moteur reçoit une transcription finale identifiée par la source, la session, le tour de parole et la révision du document. En appel, le flux distant est séparé du micro du lecteur, avec le casque obligatoire. Le microphone du lecteur ne pilote que le suivi. Écarter les requêtes obsolètes et annuler les tâches à la fin de la session. Ne pas enregistrer les conversations par défaut.

Comparer sur Mac le mode lexical avec un classement sémantique local facultatif pour les formulations qui partagent peu de mots. Commencer par sélectionner quelques candidats dans le seul document actif. Le modèle devrait choisir un identifiant de section et citer un extrait justificatif ou s’abstenir. Vérifier que la section est autorisée, que la citation existe et qu’elle répond à la précision demandée. Une correspondance textuelle seule ne garantit pas cette dernière condition. En cas de doute, garder le silence. Aucune génération de réponse personnelle. Aucun accès en écriture à la position de lecture. Une extension distante éventuelle doit faire l’objet d’un choix explicite.

## Vérification

Exécuter `node --test tests/recherche.cjs tests/suivi.cjs tests/format.cjs`. Pour les contrôles visuels, utiliser `node tests/questions-ui.cjs` et `node tests/parcours.cjs` avec Playwright et Chrome.

Les 40 demandes appariées, 20 situations sans réponse et 10 cas ambigus de [recherche.cjs](../../tests/recherche.cjs) constituent un corpus de développement. Deux tests complémentaires couvrent la source et la stabilité, puis les documents modifiés et les égalités. Les règles ont été ajustées sur ces exemples. Évaluer séparément sur des formulations inédites et des documents d’autres métiers, puis sur des conversations consenties. Mesurer les faux positifs, les réponses manquées et le délai avec le [protocole macOS](Validation-macOS.md). Les cas difficiles comprennent les négations, les questions de suivi, les synonymes absents du lexique et les précisions chiffrées.
