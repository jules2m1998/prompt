# Étude 01 — Icône et nom

Ouvrir index.html dans un navigateur. Le choix des étoiles et les essais de noms sont temporaires. La piste D est présélectionnée à titre de recommandation. Aucune des six pistes n’est validée.

- pistes.png — planche d’intentions créée par génération d’image.
- IconComposer — six documents Apple .icon autonomes. Ouvrir ces paquets dans Icon Composer pour modifier les réglages et les couches. Faire une copie avant de relancer les scripts.
- calques — dessins vectoriels de travail, carrés 1024 × 1024. Le fond SVG sert de référence de palette. Chaque document Apple utilise un dégradé automatique natif basé sur la première couleur et des formes SVG distinctes. Le masque, les ombres et les reflets des rendus sont calculés par l’outil Apple.
- rendus — sorties d’ictool, génération 27. Pour chaque symbole, six apparences macOS à 512 px, un rendu standard à 32 et 64 px, un rendu standard iOS à 512 px. Les fonds de la visionneuse ne simulent pas l’interaction dynamique d’un appareil.
- formes.js, export.cjs et rendre.sh — sources des esquisses vectorielles et scripts de construction. Depuis ce dossier, node export.cjs réécrit les couches et les fichiers icon.json. bash rendre.sh réexporte les PNG avec la version d’Icon Composer incluse dans Xcode sur ce Mac.

Prochain tour — retenir une ou deux silhouettes. Travailler la forme d’abord, puis l’opacité, la palette et le dessin monochrome pour la barre des menus. Vérifier ensuite le nom et sa disponibilité sur les marchés visés. Aucun dépôt de marque ou contrôle de disponibilité juridique n’a été effectué.
