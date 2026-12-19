# Prompt 0.16 · Première activation audio proposée

[Parcours complet](../../prototype/index.html#activation-light) · [Micro](../../prototype/index.html#micro-dark) · [Appel](../../prototype/index.html#appel-light) · [Indisponibilité](../../prototype/index.html#indisponible-dark)

## Essayer

Dans « Lecture », choisir « Suivi vocal ». Autoriser le micro simulé, puis activer « Suggestions ». Confirmer le casque et l’accord des participants. Autoriser l’audio de l’appel et lancer. Dans le prompteur, « Ma voix » et « Question reçue » utilisent toujours du texte saisi. Aucun son n’est capté.

Le lien Appel suppose que le micro est déjà autorisé. Le lien Indisponibilité suppose en plus que le modèle de suggestions n’est pas prêt. Déplier « Simulation · Aucun son capté » pour changer l’état du Mac. Choisir « Tout est disponible » puis « Réessayer » pour simuler la récupération. Réinitialiser les accès pour rejouer les refus.

## Contrat pour Claude

- Garder le démarrage manuel et automatique sans audio. Les accès déjà accordés au niveau du système ne valent pas activation des fonctions pour une autre session.
- Vérifier la disponibilité de la transcription locale et la langue avant de solliciter le micro. Pour le suivi seul, ignorer la disponibilité du modèle de suggestions et ne jamais demander l’audio de l’appel.
- À l’activation des suggestions, vérifier les capacités locales avant les autorisations. Confirmer casque ou écouteurs et accord des participants pour cet appel. Demander uniquement les accès manquants. Les suggestions utilisent aussi le micro pour interpréter les relances, même avec une lecture manuelle. Seul le suivi vocal peut faire avancer le texte par la parole.
- Distinguer autorisation et collecte. Démarrer les flux choisis au lancement. Préférer l’audio seul et limiter la source à l’application d’appel sélectionnée. Expliquer honnêtement la portée du son accessible. Valider les permissions exactes sur chaque version de macOS et selon les API utilisées. Utiliser les demandes natives du système. Les panneaux illustrés sont des simulations de leur effet.
- Respecter [les dix minutes glissantes](Prompt-v0.14.md), la suppression à l’arrêt et l’absence d’enregistrement. Le modèle local indisponible ne déclenche aucun traitement distant. Aucun démarrage automatique d’écoute à son retour.
- Préserver le document, la section, le débit et le mode de lecture encore utilisable. L’action principale de secours lance directement la présentation. Un refus déjà connu mène à une explication et aux réglages concernés. Revérifier les autorisations au retour. Ne pas répéter les demandes refusées.
- Réserver le sélecteur de scénario à la maquette. La simulation des droits reste en mémoire dans la page. La détection de matériel, les autorisations, l’audio réel et la récupération du modèle restent à valider en Swift.

| Incident | Réponse proposée |
|---|---|
| Micro refusé ou transcription indisponible | Conserver la lecture manuelle ou automatique. Désactiver les deux fonctions vocales. |
| Son de l’appel refusé | Garder le suivi vocal s’il était choisi. |
| Modèle non prêt | Continuer sans suggestions ou revérifier sans annoncer de délai. |
| Apple Intelligence désactivé | Indiquer où le réactiver. Conserver la lecture. |
| Appareil ou langue non pris en charge | Indiquer la limite sans proposer de téléchargement inutile. |
| Casque absent ou accord manquant | « Pas maintenant » revient à la configuration sans suggestions. |

[Cas d’indisponibilité Apple](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel/availability-swift.enum/unavailablereason) · [Transcription](https://developer.apple.com/documentation/speech/speechanalyzer) · [Accès audio macOS](https://support.apple.com/en-euro/guide/mac-help/mchld6aa7d23/27/mac/27)

Contrôle avec Playwright et Chrome par `node tests/acces.cjs`. [Captures des deux thèmes](../apercus/acces).
