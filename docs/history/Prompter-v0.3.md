# Prompter 0.3 — Lire et répondre sans perdre le fil

Cette proposition complète [la version 0.2](Prompter-v0.2.md). Elle remplace le saut automatique sur question par une suggestion indépendante. [Maquette](../../prototype/index.html) à conserver avec suggestions.css et suggestions.js. Les commandes de simulation du bas ne font pas partie du panneau natif.

> Mise à jour dans la [version 0.4](Prompter-v0.4.md). Le casque ou les écouteurs sont requis en mode appel à deux flux. Les haut-parleurs sont reportés. Le texte de la réponse remplace le nom de section dans l’aperçu.

## Principe

La lecture et les suggestions possèdent chacune leur position. Une question reçue ne modifie ni la section active, ni le curseur, ni la vitesse, ni l’état de lecture. Seule une action explicite transporte une réponse près de la caméra. Une suggestion correspond à un extrait du document actif. Aucun ajout de faits ou de texte improvisé. En l’absence de passage pertinent, ne rien proposer.

![Suggestion réduite](../apercus/suggestion.png)
![Réponse au survol](../apercus/reponse.png)

## Distinguer les voix sur Mac

1. Demander l’autorisation d’utiliser le micro et de capter le son de l’appel. Informer les participants et obtenir leur accord. Permettre de vérifier les deux niveaux séparément avant la session, avec casque de préférence. Prévoir un bouton d’arrêt de l’écoute. Ne pas enregistrer l’audio par défaut.
2. Garder deux flux horodatés indépendants. [SCStreamOutputType](https://developer.apple.com/documentation/screencapturekit/scstreamoutputtype) distingue microphone et audio. [SCContentFilter](https://developer.apple.com/documentation/screencapturekit/sccontentfilter) permet de sélectionner le contenu à capturer. Tester le périmètre audio réel par application, particulièrement les appels dans un navigateur. Une autre source sonore du navigateur peut se retrouver dans le même flux.
3. Traiter le micro comme source présumée du lecteur et le son de l’appel comme source distante. Ce sont des sources, pas une authentification. Plusieurs participants distants peuvent être mélangés. Avec haut-parleurs, repérer l’écho par une comparaison temporelle des flux. En cas de doute, suspendre l’alignement du micro sur le segment suspect. Ne pas supprimer toute parole locale au seul motif que la personne distante parle en même temps.
4. Chaque transcription garde sa source et ses horodatages. Le lecteur alimente le suivi lexical de la section active. Une question stabilisée de l’appel alimente uniquement la recherche dans les notes. Si les deux voix se recouvrent mais sont bien séparées, traiter les deux événements indépendamment. Si la source est ambiguë, ne pas provoquer de déplacement ni attribuer automatiquement une question.
5. Avec un seul micro partagé, la diarisation peut distinguer des tours de parole sans garantir l’identité. Prévoir une attribution explicite du lecteur avant toute utilisation automatique. Par défaut dans ce cas, laisser le déclenchement de la recherche à l’utilisateur. Si la capture de l’appel est refusée, permettre la recherche par texte et la lecture manuelle.
6. Si le modèle est désactivé, retirer la suggestion et la question en attente, annuler les recherches et couper l’analyse distante. Respecter la lecture locale. Valider la révision du document et l’identifiant de question avant d’afficher le résultat asynchrone. Un résultat périmé ne remplace jamais une suggestion plus récente. L’intégration MCP éventuelle doit suivre ces mêmes règles.

## Comportement de l’interface

- Au repos, afficher seulement le thème en dessous du panneau, sans faire bouger le texte. La discrétion visuelle ne protège pas contre la capture du bureau.
- Au survol ou à la prise de focus clavier, révéler question et extrait. Sortir avec le pointeur replie après 200 ms. Cliquer sur l’en-tête épingle ou détache. Échap replie. Ignorer ferme la suggestion et laisse la lecture intacte.
- Si la réponse est consultée ou épinglée, garder la dernière nouvelle suggestion pertinente en attente avec un bouton pour l’ouvrir. Une répétition de la question active ne doit pas effacer l’attente. Une question sans réponse ne crée aucune suggestion.
- « Lire près de la caméra » mémorise la section et le mot, arrête le défilement et place la réponse en haut. « Reprendre » restaure la position initiale en pause. En cas de réponses successives, conserver le premier point de retour.
- Dans la maquette, une suggestion exemple est présente à l’ouverture. « Ma voix » aligne du texte saisi, avec recherche intersections facultative désactivée par défaut. « Question reçue » simule le second flux par des associations fixes. Aucun micro, modèle ni serveur MCP n’est connecté.

## Recette

Lancer la lecture puis simuler une question sur un imprévu. Le compteur continue et le titre de section ne change pas. Épingler la réponse, puis simuler « Pourquoi nous rejoindre ? ». La réponse visible ne change pas et le bouton d’attente propose Motivation. Ouvrir celle-ci et la placer près de la caméra, puis reprendre au mot de départ. Vérifier aussi la question sur la disponibilité sans réponse, le mode IA désactivé, le format compact et le retour depuis la vue du public.

Pour le natif, répéter avec casque, haut-parleurs, deux personnes dans la même pièce, appel de groupe, chevauchements et changement de périphérique. Noter les erreurs d’attribution, les sauts intempestifs et le délai avant affichage. Aucun résultat audio natif n’est encore validé.
