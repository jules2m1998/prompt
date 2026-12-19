# Prompt · Comparaison des repères de lecture

[Essai synchronisé](../../styles.html) · [Couleur](../../prototype/index.html?style=color#repetition-dark) · [Minimaliste](../../prototype/index.html?style=minimal#repetition-dark)

Deux propositions à comparer avec le même texte, les mêmes pauses et la même position. Décision validée en version 0.11. La lecture utilise le mode B minimaliste par défaut et l’éditeur garde ses couleurs. Les deux styles se choisissent aussi pendant la lecture. Le sélecteur de la maquette appartient aux commandes de démonstration. L’éditeur conserve ses repères colorés.

- Couleur conserve les indications violettes, les pauses turquoise et les accents ambre.
- Minimaliste conserve le fond noir. Les consignes sont en italique après un losange. Les pauses montrent deux traits et leur durée. Le repère actif est blanc et souligné. Les éléments franchis deviennent gris. Seuls les mots à appuyer encore à lire sont ambre. Le colibri, l’onde et les commandes sont monochromes.

Le changement de style est une préférence de présentation temporaire. Garder la même section, le même mot, le même défilement et la durée des pauses. Le format des fichiers et le calcul du suivi restent indépendants de cette préférence.

![Les deux styles](../apercus/styles/comparatif.png)

![Pendant la respiration](../apercus/styles/respiration.png)

Le scénario de vérification se lance avec `node tests/styles.cjs` dans le même environnement que les autres parcours Playwright.
