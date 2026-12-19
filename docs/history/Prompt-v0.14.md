# Prompt 0.14 · Décision V1 pour macOS

Cette décision remplace les règles de contexte des maquettes 0.12 et 0.13. Les scénarios antérieurs servent à évaluer le comportement. L’implémentation native en Swift reste à réaliser par Claude.

## Ce que l’utilisateur choisit

Ouvrir un document, mettre un casque ou des écouteurs pour l’appel et activer **Suggestions**. Le suivi de lecture reste indépendant. Aucun choix de modèle, réglage de durée, seuil ou nombre de relances. Expliquer les accès et le traitement local avant activation. Obtenir l’accord des participants. Ne rien capter avant activation de la fonction concernée.

## Deux sources de texte

| Source | Usage | Durée |
|---|---|---|
| Document actif `.prompt.md` | Seule source autorisée des suggestions | Disponible tout au long de la session, même après une heure de silence |
| Transcription des deux voix | Comprendre les références, les relances et les changements de sujet | Dix dernières minutes au maximum, en mémoire vive uniquement |

Préparer les sections, passages et aperçus du document à l’ouverture. Conserver le texte original. Une sélection de passages est possible si le document est long. Ne jamais modifier les notes d’après l’appel ni interroger d’autres documents de la bibliothèque.

Distinguer le micro du lecteur et l’audio de l’application d’appel. Le lecteur peut préciser le sujet oralement. Seule une demande distante stabilisée déclenche une recherche. Une information entendue mais absente des notes ne peut pas devenir une réponse.

## Traitement proposé

1. Transcrire localement chaque source avec son origine et le temps de parole. Relâcher les tampons audio après transcription. Aucun fichier audio, historique sur disque, journal de contenu ou envoi distant.
2. Garder les segments récents dans une fenêtre glissante, y compris pendant les silences. Utiliser une horloge monotone. À 12 min 30, exclure tout contenu à 2 min 30 ou avant. Scinder les segments à cheval sur la limite ou les exclure si les mots ne sont pas datés. Ignorer un fragment tardif déjà périmé.
3. À chaque demande, transmettre au modèle local les échanges utiles encore valides, la question et les passages candidats du document. Le modèle interprète le sujet. Aucun automate de conversation à reproduire. Si le contexte manque, tenter la question seule sur le document. En cas d’ambiguïté, s’abstenir.
4. Dix minutes constituent un plafond de conservation. Si l’entrée est trop longue, privilégier la demande complète, les tours récents pertinents et les extraits utiles. Ne produire aucun résumé des échanges, même temporaire pour contourner cette limite.
5. Demander un identifiant de passage ou une abstention. Valider session, révision, requête et appartenance au document. Rejeter les résultats tardifs ou fondés sur du contexte expiré. Rendre l’extrait original depuis le fichier. Une référence valide peut être hors sujet, ce qui doit être mesuré.
6. Éviter qu’une session de modèle conserve les anciens tours après leur expiration. Proposition initiale, reconstruire chaque requête sans historique implicite et annuler les tâches devenues périmées. Purger aussi les copies, questions affichées et caches dérivés de l’appel. Le document demeure disponible.
7. À la désactivation, à la fin de session, au changement de document ou à la perte d’une source requise, arrêter les suggestions, annuler le travail et vider leur contexte. Le mode manuel reste disponible. La réactivation repart sans historique.

## Comportement de lecture

Conserver la capsule « Suggestion », son aperçu utile et le texte complet au survol. Aucun logo de fournisseur. Le panneau explicatif du prototype reste réservé aux essais. Seul l’utilisateur peut transférer un passage au premier plan puis revenir au mot quitté. Pour simplifier, ignorer une nouvelle proposition pendant la consultation d’une autre. Sans correspondance, retirer toute ancienne capsule repliée. Ne jamais déplacer le curseur.

Si les ressources locales ou la langue manquent, expliquer l’indisponibilité dans la configuration et laisser les autres fonctions disponibles selon leurs propres prérequis. Pas de bascule vers un service distant.

## Après la V1

Étudier un résumé évolutif seulement si les essais montrent un besoin de retrouver des échanges anciens. L’enregistrement et l’historique persistant restent hors périmètre. Reporter la file de suggestions, les interruptions avancées, les haut-parleurs, la reconnaissance des personnes, les intégrations externes et iOS. Aucune de ces pistes ne constitue une autorisation de conserver une conversation.

[Essai suivant](Essai-local.md) · [Validation complète sur Mac](Validation-macOS.md) · [Format](../Format.md)
