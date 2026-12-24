# jsPsych embarqué — provenance

Ces fichiers sont copiés **tels quels** depuis npm et versionnés dans le dépôt.
La page `flanker.html` ne charge rien depuis Internet : la version utilisée ne
peut donc pas changer entre deux passations, ce qui est indispensable pour que
les données d'une étude restent comparables d'un bout à l'autre.

| Fichier | Paquet npm | Version | Licence |
|---|---|---|---|
| `jspsych.js` | `jspsych` (`dist/index.browser.min.js`) | 8.5.0 | MIT |
| `plugin-html-button-response.js` | `@jspsych/plugin-html-button-response` (`dist/index.browser.min.js`) | 2.1.0 | MIT |

Téléchargé le 24 décembre 2026 (`npm pack jspsych@8.5.0`).

Empreintes SHA-256, pour vérifier que les fichiers n'ont pas été modifiés
(`sha256sum vendor/jspsych-8.5.0/*.js`) :

```
9a0e7e72b5db4e83ade7a003b4382854a3722c4c885b92bcc569b55ba8c4345d  jspsych.js
d4df2ebfd7dfac1451198dcb2b3ea45ad810eda7aa24e45e6851e1b531cbf0c9  plugin-html-button-response.js
```

La feuille de style `jspsych.css` du paquet **n'est pas** embarquée : elle pèse
475 ko parce qu'elle contient la police Open Sans encodée en base64. Charger une
police retarde le premier affichage, ce qui fausserait les premiers essais.
`flanker.html` utilise donc la police du système et son propre style.

jsPsych est publié sous licence MIT (© Josh de Leeuw et contributeurs).
Référence : de Leeuw, J. R., Gilbert, R. A., & Luchterhandt, B. (2023).
jsPsych: Enabling an open-source collaborative ecosystem of behavioral
experiments. *Journal of Open Source Software*, 8(85), 5351.

## Générateur de QR code (page d'export seulement)

| Fichier | Paquet npm | Version | Licence |
|---|---|---|---|
| `../qrcode-generator-1.4.4/qrcode.js` | `qrcode-generator` | 1.4.4 | MIT |

Il sert uniquement dans `flanker-export.html`, pour dessiner le QR code de
la clé d'étude **dans le navigateur du coach**. La clé n'est jamais envoyée
nulle part : elle est saisie dans la page et transformée en image sur place.
