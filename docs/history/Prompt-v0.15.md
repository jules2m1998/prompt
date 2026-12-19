# Prompt 0.15 · Première utilisation proposée

[Installation en clair](../../prototype/index.html#installation-light) · [En sombre](../../prototype/index.html#installation-dark) · [Accès direct à l’accueil](../../prototype/index.html#bienvenue-auto)

## Objectif

Depuis le premier lancement, un clic suffit pour placer un exemple près de la caméra. Aucun assistant à parcourir, compte à créer, accès audio à autoriser ou modèle à télécharger pour lire manuellement.

1. **Installation** — Hypothèse de distribution directe sur Mac. Simuler le dépôt de Prompt dans Applications. Le bouton alternatif sert à tester la maquette sans glisser. La distribution et les écrans système restent à valider. Aucun installateur à développer à partir de cette fenêtre.
2. **Bienvenue** — Présenter une illustration adaptée au thème. Donner la priorité à l’exemple, puis au texte libre. Garder l’ouverture d’un document en accès secondaire. Ne plus interposer l’ancien tour guidé. Après le premier essai terminé, ouvrir directement la bibliothèque aux lancements suivants. Rendre l’exemple accessible depuis l’aide.
3. **Exemple** — Ouvrir le prompteur B au premier mot, en pause. L’exemple court montre une consigne de regard, une respiration et deux accents. Conserver les contrôles existants. La barre d’aide du bas est réservée à l’essai. La diapositive décorative simule le bureau de présentation. Le produit natif ne crée aucune diapositive.
4. **Texte personnel** — Accepter directement du texte ordinaire, même sans titre ni section. Désactiver le lancement si le texte ne contient que des espaces. Un document structuré ouvert par fichier passe par l’éditeur existant. Garder un brouillon récupérable dans l’application native en cas de fermeture accidentelle.
5. **Fin** — Permettre de relire, de modifier ou d’ajouter à la bibliothèque. Ne pas enregistrer l’exemple comme document personnel. Dans la maquette, les créations restent en mémoire dans la page. Exporter depuis l’éditeur pour conserver un fichier.

## Options à découvrir plus tard

Depuis la bibliothèque, « Configurer la session » permet d’activer le suivi vocal ou les suggestions. Expliquer chaque source avant sa première utilisation et demander seulement les accès nécessaires. Les suggestions nécessitent un casque ou des écouteurs et l’accord des participants. En cas de refus, de langue ou de modèle indisponible, conserver les notes et la position. Proposer la lecture manuelle immédiatement. Aucun envoi distant. Appliquer [la décision 0.14](Prompt-v0.14.md).

## Vérification

Exécuter `node tests/debut.cjs` avec Playwright et Chrome. Les [captures des deux thèmes](../apercus/debut) montrent les cinq états. La distribution réelle, les autorisations système et la persistance entre lancements ne sont pas simulées.
