# Intégration macOS, sauvegarde et incidents

Ces conventions de départ rendent la V1 implémentable sans multiplier les préférences. Les mécanismes précis dépendent des essais AppKit. Priorité au contrôle du lecteur et à la récupération des données.

## Fenêtres et écrans

- Application visible dans le Dock. Bibliothèque au lancement après la découverte. Un seul document en lecture à la fois, plusieurs fichiers possibles dans la bibliothèque. Lors d’un second lancement, réactiver la fenêtre existante. Ne pas lancer automatiquement à la connexion.
- Menu de barre système pendant une session, avec nom du document, reprise ou pause, masquage ou réapparition, choix d’écran si nécessaire, bibliothèque, réglages et fin de session. Montrer l’état des sources et permettre de couper les suggestions sans couper le suivi indépendant.
- Fermer la bibliothèque ou l’éditeur laisse la session active. Ouvrir les réglages pendant une lecture la met en pause et suspend les traitements audio. Reprise volontaire au mot conservé. Quitter termine la session et traite les brouillons non enregistrés. Aucun micro laissé actif après fermeture du dernier panneau de session.
- Panneau centré en haut de l’écran choisi. Par défaut écran principal avec caméra intégrée si disponible, sinon écran de la fenêtre de départ. Éviter la découpe physique et respecter la barre des menus. Sans encoche, conserver la forme noire, ancrée en haut. Dimensionner en points, limiter aux bornes visibles, ne jamais étirer entre deux écrans. Tester Spaces, Stage Manager et plein écran. En cas d’impossibilité, proposer une fenêtre standard flottante.
- Si l’écran disparaît, masquer et suspendre avant tout transfert. Laisser choisir l’écran de reprise. Ne pas révéler les notes sur un moniteur potentiellement partagé. Masquer retire toutes les surfaces privées, suspend le défilement et les sources, invalide les tâches et purge le contexte de suggestions. Conserver le mot pour la reprise locale. Afficher à nouveau en pause, sans réactiver de source de façon implicite.
- [Partage](Partage-integral.md). Conseiller le partage d’une fenêtre ou d’un onglet et un essai depuis un second appareil. Aucun témoin « invisible ». Pas de capture vidéo du bureau par Prompt pour le lecteur courant. Une éventuelle étude de protection reste isolée.

## Raccourcis de départ

| Contexte | Action | Touche proposée |
|---|---|---|
| Application | Nouveau, ouvrir, enregistrer | ⌘N, ⌘O, ⌘S |
| Application | Réglages, fermer la fenêtre, quitter | ⌘, · ⌘W · ⌘Q |
| Éditeur | Gras, italique, souligné | ⌘B, ⌘I, ⌘U |
| Éditeur | Annuler, rétablir | ⌘Z, ⇧⌘Z |
| Lecteur au premier plan | Lecture ou pause, mot précédent ou suivant | Espace, ← ou → |
| Lecteur au premier plan | Section précédente ou suivante | ⌥← ou ⌥→ |
| Suggestion focalisée | Transférer, ignorer | Retour, Échap |
| Lecteur | Fermer d’abord la suggestion, sinon réduire le panneau | Échap |
| Session active | Masquer ou réafficher en pause | ⌃⌥⌘H, à tester sur le Mac cible |

Lettres et flèches ne doivent jamais détourner la saisie d’un champ ou d’une autre application. Seul le masquage mérite un raccourci global. En cas de conflit, proposer une autre combinaison et conserver l’action de menu. H seul appartient exclusivement à la simulation de visioconférence. La molette agit sur la zone de lecture. Toute action manuelle suspend l’avancement concurrent.

## Documents et récupération

1. Créer un brouillon local récupérable dès la première modification. Ne jamais ajouter automatiquement l’exemple aux fichiers personnels. Les favoris et dossiers logiques restent dans la bibliothèque. Supprimer une référence de bibliothèque ne détruit pas le fichier.
2. Conserver les fichiers choisis à leur emplacement. Enregistrer les autorisations de réouverture selon les contraintes du sandbox. Gérer l’ouverture Finder et le dépôt. Reconnaître les suffixes composés `.prompt.md` et `.prompter.md` sans revendiquer tous les Markdown comme type par défaut. Tester l’association réelle. Proposer « Ouvrir avec » et un sélecteur de fichier en secours.
3. Au premier enregistrement choisir un emplacement. Après modification valide, sauvegarder automatiquement avec écriture atomique coordonnée. Conserver la dernière version valide et un brouillon de récupération si le contenu est incomplet. ⌘S force l’enregistrement. Pour un simple texte ou un ancien format, proposer une copie `.prompt.md` au lieu de remplacer la source à l’import.
4. Avant écriture, vérifier la révision du fichier. Si une autre application l’a changé et que le brouillon est modifié, offrir « Enregistrer une copie », « Comparer » et « Garder le brouillon ». Aucune résolution automatique destructive. Un fichier placé dans iCloud Drive utilise le comportement du dossier. Ne promettre ni disponibilité hors ligne ni synchronisation applicative.
5. La session utilise une copie de lecture figée. Proposer le rechargement explicitement en pause. Revenir à l’identifiant de section si possible et confirmer la position si le texte a changé. Supprimer les suggestions, le contexte et les anciens résultats. Ne jamais sauter à un autre document reçu du Finder en pleine présentation.
6. À la fin explicite, supprimer le point de reprise. Après incident, proposer la récupération du texte validé ou du brouillon et une reprise en pause uniquement si la révision correspond. Ne conserver aucune transcription, aucun extrait de conversation ni flux audio dans la récupération.

## Scénarios d’erreur

| Incident | Réaction immédiate | Retour à la normale |
|---|---|---|
| Casque retiré ou changement de source | Suspendre l’analyse de l’appel, vider le contexte et signaler le changement. En cas de doute sur le micro, suspendre aussi le suivi | Vérification de la route et reprise volontaire |
| Micro perdu ou transcription indisponible | Arrêter les fonctions dépendantes, conserver le mot, proposer Manuel | Revérifier ressources et droits |
| Audio distant ou modèle indisponible | Désactiver les suggestions et purger. Garder le suivi indépendant si valide | Réessayer sur demande |
| Alignement incertain ou voix simultanées | Garder le mot. Ignorer les segments ambigus | Attendre un repère fiable ou une intervention manuelle |
| Fichier déplacé ou accès expiré | Lecture courante sur copie figée. Ne pas recréer à l’ancienne adresse | Localiser le fichier ou enregistrer une copie |
| Disque plein ou écriture refusée | Indiquer « Modifications non enregistrées », conserver l’édition en mémoire | Réessayer ou exporter ailleurs avant fermeture |
| Veille, verrouillage, bascule d’utilisateur | Suspendre, masquer et purger les flux et le contexte | Reprise explicite après vérification des sources |
| Plantage ou arrêt inattendu | Aucune reprise d’écoute automatique | Restaurer le brouillon en pause après confirmation |
