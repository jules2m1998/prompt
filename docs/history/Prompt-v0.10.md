# Prompt 0.10 · Repères de prise de parole

Proposition à évaluer sur [le même entretien dans l’éditeur](../../prototype/index.html#reperes-light) et [sous la caméra](../../prototype/index.html#repetition-dark). Le fichier [repetition.prompter.md](../../repetition.prompter.md) contient deux sections.

## Rédaction

![Exemple de discours](../apercus/v10/texte.png)

- Placer le curseur entre deux mots ou après une phrase, choisir Respirer puis 0,5, 1 ou 2 secondes. Une sélection place la pause à sa fin.
- Sélectionner les mots à souligner oralement et choisir Accentuer. Refaire le geste sur le passage pour retirer l’accent. Préserver le gras et l’italique indépendamment.
- Choisir Indication avant le passage concerné. Les quatre exemples sont modifiables. Une indication libre peut contenir jusqu’à 32 caractères. Sur une sélection, elle se place au début.
- Cliquer sur une pause ou une indication pour modifier ou retirer le repère. Répéter garde le document dans la bibliothèque temporaire et ouvre la section en lecture manuelle sans suggestions. Appuyer sur ▶ pour démarrer. Préparer mes notes permet de revenir au texte. Configurer conserve le parcours normal.

## Lecture

![Pendant la respiration](../apercus/v10/pause.png)

Le lecteur prononce les mots blancs et accentue les mots ambre. Les repères non prononcés sont plus petits, avec un symbole et un fond. Le contour apparaît au moment concerné et le repère s’estompe après le passage. Une consigne de jeu reste une aide visuelle. Elle ne déclenche aucune action sur le Mac.

En automatique, ajouter la durée de la respiration avant de franchir le mot suivant. En manuel ou pendant le suivi vocal simulé, seule la progression du lecteur fait avancer le texte. Les indications et les respirations restent hors du compteur, de l’alignement vocal et des aperçus de réponse. La durée estimée dans la bibliothèque inclut les pauses.

## Transmission à Claude

Pour Swift, représenter une respiration ou une consigne par une annotation ancrée au texte et l’accent par une plage attribuée. Conserver les repères au changement de section, en réordonnant les sections et à l’export. En fenêtre étroite, tester les indications longues et les retours à la ligne avec une seule ligne de lecture. La maquette peut tronquer les indications très longues. Vérifier sur appareil la lecture avec VoiceOver et le confort au regard. La couleur et le rythme demandent une validation par l’utilisateur.
