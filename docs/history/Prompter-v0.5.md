# Prompter 0.5 — Préparer les aperçus avant l’appel

Décision validée — préparer les aperçus au chargement du document pour éviter toute attente de résumé pendant la conversation. Cette version complète [les règles de lecture 0.4](Prompter-v0.4.md). L’application native reste à développer.

[Ouvrir la préparation](../../prototype/index.html#preparation) · [Exemple de fichier](../../entretien.prompter.md)

![Préparation d’une réponse](../apercus/preparation.png)

## Parcours de la maquette

1. « Préparer mes notes » met en pause et ouvre une copie de travail. La section suggérée est présélectionnée si elle existe, sinon la section en cours. « Annuler » ou Échap conserve le document actif et la position en pause.
2. « Importer » lit un fichier texte UTF-8 local. Un import valide remplace le brouillon. Un import invalide signale la cause sans effacer le brouillon ni toucher au document actif.
3. Choisir une section montre ses questions, la réponse complète en lecture seule et l’aperçu modifiable. La capsule reproduit la suggestion au fil de la frappe. « Utiliser le début du texte » retire la personnalisation. La navigation entre sections conserve les corrections du brouillon.
4. « Exporter » télécharge une copie au format .prompter.md avec les aperçus personnalisés. Le fichier d’origine reste intact. Les extraits automatiques sont recalculés à la prochaine ouverture. Le prototype ne conserve rien après rechargement de la page.
5. « Ouvrir le prompteur » applique le brouillon en mémoire, remet le curseur au début de la section sélectionnée et efface les anciennes suggestions et positions de retour. « Question reçue » permet de simuler chacune des questions importées. Une section sans question reste disponible pour la lecture.

## Grammaire proposée

- Première ligne non vide — `# Titre`. Une ou plusieurs sections `## Nom {#identifiant}`. Identifiant conforme à `[a-z][a-z0-9-]*` et unique. À l’import sans identifiant, en créer un et le conserver à l’export.
- Dans une section, zéro à plusieurs lignes `? Question`, puis au plus une ligne `= Aperçu`, puis une réponse non vide. Les lignes vides entre ces éléments sont admises. Ces préfixes en début de ligne sont réservés. Préserver les paragraphes à l’export.
- Afficher le texte importé comme texte brut. Seule la réponse alimente le suivi de lecture. Associer plusieurs formulations de question à la même réponse et afficher celle effectivement sélectionnée.

## Préparation locale prévue pour le natif

Ne jamais écraser un aperçu rédigé par la personne. S’il manque, afficher immédiatement un extrait de la réponse, puis préparer une proposition de résumé local avant l’appel si le modèle est disponible. La proposition peut être relue, corrigée ou ignorée. Un résultat tardif ne doit écraser ni une modification manuelle ni une nouvelle version de la réponse. Ne jamais changer l’aperçu en cours de lecture. Les réglages audio, le casque requis pour le mode conversation et les haut-parleurs reportés restent définis dans la version 0.4.

## Recette

Importer un document avec plusieurs questions, des paragraphes, des lignes vides et une section sans identifiant. Modifier un aperçu, vérifier la capsule, importer un fichier invalide, puis exporter et réimporter le brouillon intact. Sélectionner la deuxième question et vérifier le libellé affiché au survol. Vérifier qu’aucun aperçu ni aucune question n’apparaît dans la lecture principale. Tester aussi l’annulation en milieu de lecture.
