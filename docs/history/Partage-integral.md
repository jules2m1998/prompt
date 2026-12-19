# Prompt · Faisabilité du partage intégral sur Mac

Étude du 19 décembre 2026. Le Mac examiné indique macOS 27.2.1 et le SDK macOS 27.2. Vérification des déclarations publiques de développement uniquement. Aucune capture du bureau, installation ou réunion effectuée.

## Critère de réussite

Prompt reste lisible localement, animations et suggestions comprises. À distance, le contenu placé dessous reste lisible et à jour, même pendant une transition. Une bande noire, une ombre, un trou transparent mal composé ou une image figée ne satisfont pas le besoin. Une seule image qui révèle du texte privé invalide la configuration. Limiter la promesse à la source effectivement testée.

## Pistes indépendantes

### A · Le client de réunion capture directement l’écran physique

[Apple déconseille NSWindow.SharingType.none](https://developer.apple.com/documentation/appkit/nswindow/sharingtype-swift.enum/none). La présence du symbole dans le SDK et certains anciens commentaires ne garantissent pas son efficacité. Le niveau flottant du panneau ne détermine pas son exclusion du flux.

[AVSampleBufferDisplayLayer.preventsCapture](https://developer.apple.com/documentation/avfoundation/avsamplebufferdisplaylayer/preventscapture) protège les données d’image de cette couche. Le SDK local déclare la propriété depuis macOS 10.15. Il ne garantit pas la disparition complète d’une fenêtre AppKit.

[Essai indépendant sur macOS 26.7](https://zenn.dev/d_date/articles/macos-capture-protection-preventscapture?locale=en) — une couche protégée employée comme masque de la vue a exclu le contenu dans sept chemins de capture, dont SCStream sur un écran. Cette composition n’est pas un contrat de SwiftUI. Le résultat en réunion et sur le système actuel reste inconnu.

Premier essai Swift proposé à Claude, isolé du produit et sans notes personnelles. Comparer un panneau témoin ordinaire à un panneau sans fond ni ombre système où tout le dessin, y compris fond noir, texte, accents, commandes et suggestion, appartient à la même vue masquée. Tester séparément tout panneau secondaire. Ne recourir à aucune API privée. Rejeter cette piste comme protection si le masque échoue, si le texte local disparaît, ou si un artefact reste visible à distance.

### B · Prompt produit une vue filtrée du même bureau

[SCContentFilter](https://developer.apple.com/documentation/screencapturekit/sccontentfilter/init%28display%3Aexcludingapplications%3Aexceptingwindows%3A%29) permet au producteur d’un flux d’en exclure des applications. Le SDK local expose ce filtre depuis macOS 12.3. Prompt pourrait exclure toute son application, y compris sa fenêtre de restitution, et afficher le bureau filtré dans une fenêtre distincte « Présentation ». Partager uniquement cette fenêtre depuis le client. Ce chemin conserve les changements d’application sur le bureau réel. Il exige une autorisation de capture d’écran supplémentaire et ne modifie pas les flux créés par les autres logiciels.

Tester les boucles de retour vidéo, la mise à jour de la fenêtre lorsqu’elle est couverte, la visibilité du pointeur, les dialogues système, les changements de Space, le redimensionnement et la latence. Ne jamais remplacer le flux filtré par une image brute si le filtre échoue. Un document privé ouvert dans une autre application reste exposé. Ne pas supposer que l’utilisateur a sélectionné la bonne fenêtre.

### C · Un écran virtuel complet sur un seul Mac

Utiliser [DeskPad](https://github.com/Stengo/DeskPad) comme témoin indépendant, sans l’intégrer à Prompt. Placer les applications publiques sur l’écran virtuel étendu et afficher sa vue sur le Mac. Maintenir Prompt sur l’écran physique, y compris quand le pointeur change d’écran. Dans le sélecteur de réunion, partager l’écran virtuel entier s’il est proposé. Vérifier qu’il ne s’agit pas d’une recopie de l’écran physique. Vérifier le sort du partage si l’écran virtuel disparaît. Ne pas activer le partage de tous les moniteurs.

## Protocole commun pour Claude

1. Utiliser deux appareils et des participants informés. Sur le Mac, afficher une mire quadrillée avec compteur animé sous l’emplacement du panneau. Employer des repères fictifs distincts pour le texte principal, la suggestion et les réglages. Contrôler la lisibilité locale et la mise à jour de la mire.
2. Commencer par un écran physique partagé directement avec le panneau ordinaire. Vérifier que le destinataire peut reconnaître le témoin. Répéter avec la variante A sans changer la source. Tester B et C avec leurs propres sources. Commencer sans accès audio, avec des suggestions simulées.
3. Côté destinataire, examiner le flux effectivement reçu. Avec accord, enregistrer le contenu fictif pour revoir les transitions image par image. Tester ouverture et fermeture, survol, épinglage, changement de diapositive et d’application, plein écran, changement de bureau, veille, relance du partage et arrêt du filtre. Contrôler aussi les aperçus et les enregistrements intégrés séparément.
4. Pour chaque essai, noter macOS et build, puce, logiciel et version, navigateur éventuel, source exacte, variante, lisibilité locale, présence de texte ou artefacts à distance, animation de la mire et latence. Refaire les tests après une mise à jour. Un test de capture locale seul est insuffisant.

| Récepteur de test | A · écran physique | B · fenêtre filtrée | C · écran virtuel |
|---|---|---|---|
| Zoom sur Mac | À tester | À tester | À tester |
| Meet dans Chrome | À tester | À tester | À tester |
| Teams sur Mac | À tester | À tester | À tester |

## Décision proposée

Garder le conseil de partager une fenêtre ou un onglet pour la V1. Tester A en priorité pour la demande stricte et C comme comparaison pour le besoin multi-application. Étudier B si la sélection d’une fenêtre dédiée convient et si le coût de capture est acceptable. Garder le masquage manuel et ne jamais annoncer une invisibilité universelle.

[Simulation 0.17](../../visio.html#bureau-light-question) · [Plan de validation](Validation-macOS.md)
