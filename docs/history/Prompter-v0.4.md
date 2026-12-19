# Prompter 0.4 — Aperçu des réponses et prérequis audio

Cette version remplace les règles de la [0.3](Prompter-v0.3.md) sur le contenu de la capsule et l’usage des haut-parleurs. Les autres interactions restent valables. [Maquette interactive](../../prototype/index.html) · [Notes d’exemple](../../entretien.prompter.md)

## Principe validé

L’utilisateur garde le contrôle de son discours. Une suggestion ne change ni le texte lu, ni le curseur, ni la vitesse. Seule l’action « Lire près de la caméra » déplace la réponse dans le panneau principal. « Reprendre » restaure la section et le mot mémorisés, en pause.

## Aperçu

La personne doit pouvoir juger la pertinence de la réponse avant de déplacer le pointeur. Afficher « Suggestion » et une idée concrète sur une ou deux lignes. Utiliser un fond sombre neutre et une typographie lisible. Le chevron indique le déploiement. Aucune étoile, marque, mention de modèle ou couleur associée au moteur dans l’interface de lecture. Les autorisations, les sources audio et les informations sur le traitement des données restent explicites dans la configuration.

![Aperçu au repos](../apercus/apercu-court.png)

Au survol ou au focus clavier, révéler la question et la réponse intégrale des notes. Le résumé ne fait jamais partie du texte à prononcer. Si une autre question arrive, appliquer la même règle d’aperçu à la suggestion suivante sans remplacer la réponse consultée. Sans réponse pertinente, ne créer aucune suggestion.

![Lecture au survol](../apercus/apercu-complet.png)

## Format et ordre de préférence

1. Utiliser l’aperçu fourni par l’auteur. La ligne facultative `= ` suit les lignes de questions et précède le corps. Une seule par section. L’exclure de l’alignement, du décompte de mots et de la réponse complète. Le futur éditeur doit la préserver.
2. Proposition pour le natif uniquement. Si aucun aperçu n’est fourni, proposer un résumé local pendant la préparation du document. Viser une formule courte avec le problème et l’action, en gardant les noms, nombres, négations et nuances. Ne pas transformer une proposition en résultat acquis. Permettre la vérification et la correction avant l’appel. Invalider le résumé automatique dès que le texte change. [Foundation Models](https://developer.apple.com/documentation/foundationmodels) est une piste à évaluer en français.
3. En l’absence de résumé utilisable, prendre la première phrase ou les premiers mots du texte. La démo coupe autour de 72 caractères à une frontière de mots et ajoute des points de suspension si elle coupe la phrase. Limiter visuellement à deux lignes selon la largeur.

La maquette applique les étapes 1 et 3. Le document intégré est une copie du fichier exemple. Les questions et les réponses sont associées à l’avance. Aucun modèle ou périphérique audio connecté.

## Prérequis de la première version native

Pour une visioconférence avec suivi de la voix et suggestions à partir du son distant, utiliser obligatoirement un casque ou des écouteurs comme sortie de l’appel. Le micro peut rester celui du Mac. Vérifier la sortie de l’appel et rappeler ce prérequis avant l’activation. Si la sortie ne peut pas être vérifiée, demander confirmation. Si le son repasse sur les haut-parleurs, suspendre le traitement automatique des deux flux, garder la position et permettre la lecture manuelle. La lecture seule n’exige aucun accessoire.

## À faire plus tard

- [ ] Prendre en charge les haut-parleurs du Mac, étudier l’annulation d’écho et comparer les flux horodatés.
- [ ] Tester la voix distante reprise par le micro, la parole simultanée et les changements de sortie avant de lever le prérequis.
- [ ] Étudier séparément le cas de plusieurs personnes dans une même pièce avec un seul micro.

## Vérification

Tester « Difficulté » pour l’aperçu rédigé, puis « Présentation » pour l’extrait automatique. Épingler une réponse, recevoir une deuxième question, répéter la première et vérifier que la deuxième reste en attente. Vérifier la reprise au même mot, l’absence de suggestion sans réponse et la désactivation des suggestions. Les tests de casque et de changement de sortie relèvent du futur prototype natif.
