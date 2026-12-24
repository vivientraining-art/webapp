# Tâche de Flanker — guide complet

Version du test : **flanker-1.1.0** (affichée en bas de l'écran de passation,
et enregistrée sur chaque ligne de données).

---

## 1. Ce qui a été ajouté

Trois fichiers nouveaux, et **rien d'autre n'a été touché** dans l'application
de suivi de l'association.

| Fichier | À quoi ça sert | Qui l'ouvre |
|---|---|---|
| `flanker.html` | La passation. Sans compte, sans connexion. | Les participants, sur leur téléphone |
| `flanker-export.html` | Liste des passations reçues, export CSV, QR code de la clé. | Toi seul, après connexion |
| `supabase-etude-flanker.sql` | Crée la base de l'étude. | Toi, une fois, dans Supabase |

Plus : `flanker-sequence.js` (fabrication de l'ordre des essais),
`vendor/jspsych-8.5.0/` (jsPsych embarqué),
`vendor/qrcode-generator-1.4.4/` (QR code),
`outils-flanker/simuler-donnees.js` et `exemple-donnees-simulees.csv`.

---

## 2. Mise en place, pas à pas

À faire **une seule fois**, dans l'ordre. Compte 20 minutes.

### Étape 1 — Créer le projet d'étude

1. Va sur [supabase.com](https://supabase.com) et connecte-toi.
2. **New project**. Important : **ne choisis pas** l'organisation qui contient
   la base de l'association — ou, si tu n'as qu'une organisation, ce n'est pas
   grave : ce qui compte, c'est que ce soit un **projet différent**.
3. Remplis :
   - **Name** : `etude-flanker`
   - **Database Password** : clique sur « Generate a password » et
     **enregistre-le dans ton gestionnaire de mots de passe**. Tu n'en auras
     pas besoin pour l'application, mais tu ne pourras plus le revoir.
   - **Region** : une région **européenne**. Prends **Paris (eu-west-3)** si
     elle est proposée, sinon **Frankfurt (eu-central-1)**.
     ⚠ La région ne peut plus être changée après. C'est elle qui détermine le
     pays d'hébergement, donc ne passe pas vite sur ce choix.
4. **Create new project**, puis attends deux minutes.

### Étape 2 — Choisir ta clé d'étude

C'est le code que les participants fourniront (par QR code) pour pouvoir
envoyer leurs données. **Il ne doit exister nulle part ailleurs que dans ta
base et dans ton gestionnaire de mots de passe.** Ne me l'envoie pas, ne
l'écris pas dans un message.

Pour en tirer une : prends trois mots sans rapport et deux chiffres, par
exemple `ardoise-citron-balise-47`. Une vingtaine de caractères suffit.

### Étape 3 — Créer les tables

1. Dans ton projet d'étude : menu de gauche → **SQL Editor** → **New query**.
2. Ouvre `supabase-etude-flanker.sql` et copie **tout** son contenu dans
   l'éditeur.
3. **Tout ce que tu dois remplir est dans la partie 2, et nulle part
   ailleurs.** Deux endroits :

   **2.2 — ta clé.** Remplace `METS-TA-CLE-ICI` par la clé choisie à
   l'étape 2, en gardant les apostrophes :
   ```sql
   values ('cle_etude', 'ardoise-citron-balise-47')
   ```

   **2.3 — tes effectifs.** Ils sont déjà posés : Milly 12, Boutigny 13,
   Gironville 12, soit 37 codes (`M01`–`M12`, `B01`–`B13`, `G01`–`G12`).
   Si quelqu'un arrive en cours de route, change le nombre de la ligne
   concernée et relance le script :
   ```sql
   select 'M' || lpad(g::text, 2, '0'), 'milly'      from generate_series(1, 12) as g
   ```
   La première lettre du code dit le groupe : `M` pour Milly, `B` pour
   Boutigny, `G` pour Gironville. Tu n'as donc aucune liste de codes à
   tenir.

   Ces trois lignes **font foi** : tout code qui n'en vient pas est
   désactivé à chaque exécution. Tu ne peux donc pas traîner les codes
   d'un essai précédent dans la liste que verront tes participants.
4. Clique sur **Run**.
5. En bas, un tableau de **dix lignes** s'affiche. **La colonne « ok » doit
   dire `true` partout.** La colonne « details » dit quoi regarder si ce
   n'est pas le cas. La dernière ligne indique `mode : test` : c'est voulu.

   L'éditeur SQL de Supabase n'affiche que le résultat de la dernière
   requête : c'est pourquoi les dix vérifications tiennent en une seule.

Si quelque chose dit `false`, ne continue pas : envoie-moi le message d'erreur.

### Étape 4 — Créer ton compte de chercheur

1. Menu de gauche → **Authentication** → **Users** → **Add user** →
   **Create new user**.
2. Mets ton adresse e-mail et un mot de passe solide. Coche **Auto Confirm User**.
3. Puis → **Authentication** → **Sign In / Providers** (ou **Providers** selon
   la version) → désactive **Allow new users to sign up**.
   Sans ça, n'importe qui pourrait se créer un compte et lire tes données.

### Étape 5 — Brancher les pages sur la base

1. Menu de gauche → **Project Settings** → **Data API**.
2. Relève deux valeurs :
   - **Project URL** (ressemble à `https://abcdefgh.supabase.co`)
   - **Publishable key** (ou **anon public**), qui commence par `sb_publishable_`
3. Ces deux valeurs **ne sont pas des secrets** : elles sont faites pour être
   publiques et finiront de toute façon dans le dépôt. Tu as deux options :
   - **le plus simple** : donne-les-moi, je les mets en place et je publie ;
   - **toi-même** : dans `flanker.html` **et** dans `flanker-export.html`,
     remplace les deux lignes :
     ```js
     const ETUDE_URL = 'https://VOTRE-PROJET-ETUDE.supabase.co';
     const ETUDE_KEY = 'VOTRE_CLE_PUBLIQUE_ETUDE';
     ```

⚠ **Ta clé d'étude, ton mot de passe et le mot de passe de la base ne vont
jamais dans ces fichiers.** Seulement ces deux valeurs publiques.

### Étape 6 — Le QR code

1. Ouvre `flanker-export.html`, connecte-toi avec le compte de l'étape 4.
2. En bas, tape ta clé d'étude dans le champ prévu → **Afficher le QR code**.
3. **Imprime-le** et garde-le avec toi pendant les séances.

Le QR est fabriqué dans ton navigateur : la clé n'est envoyée à personne et
n'est pas enregistrée. Mais le QR **contient** la clé : traite-le comme la clé
elle-même, ne le publie pas et ne l'envoie pas par message.

---

## 2 bis. Le groupe, et pourquoi il n'est pas demandé en séance

Chaque participant appartient à un seul groupe et y reste les trois
semaines. Le groupe est donc **dans la première lettre de son code** :
`M01` est à Milly, `B04` à Boutigny, `G12` à Gironville. La base le
recopie toute seule sur chaque passation. Le participant n'a rien à
saisir de plus — ton créneau de 5 minutes est déjà assez serré comme ça —
et aucune erreur d'étiquetage n'est possible.

La lettre révèle le cours, jamais la condition faite ce jour-là.

**La liste déroulante est classée par cours.** Un participant de Milly
ouvre la liste et trouve ses codes sous l'intertitre « Milly — lundi »,
sans avoir à parcourir les 37. C'est ce qui évite qu'il choisisse, un peu
pressé, le code de quelqu'un d'autre. Garde quand même le réflexe de
donner à chacun **une carte avec son code dessus** le jour de la
familiarisation.

| Groupe | Créneau | Familiarisation | Semaines 1, 2, 3 | Rattrapage |
|---|---|---|---|---|
| Milly | lundi 20h–21h | 22 février | 1, 8, 15 mars | 22 mars |
| Boutigny | mardi 20h–21h | 23 février | 2, 9, 16 mars | 23 mars |
| Gironville | jeudi 20h30–21h30 | 25 février | 4, 11, 18 mars | 25 mars |

**Ce qui est enregistré, c'est le groupe, jamais la condition.** Le carré
latin qui relie (groupe, semaine) à résistance / aérobie / mobilité reste
dans ton protocole, hors de la base. Les données brutes ne disent donc
jamais quelle séance a été faite : tu continues d'analyser sur des
conditions codées, comme ton protocole le prévoit, et tu colles
l'étiquette au dernier moment.

Un groupe enregistré est **figé**. Si tu corriges le groupe d'un code plus
tard, les passations déjà reçues gardent la valeur qu'elles avaient : une
correction ne réécrit jamais le passé.

---

## 3. Une séance, concrètement

1. Le participant scanne ton QR code → la page s'ouvre, la clé est remplie.
   (Sur un téléphone qui a déjà servi, il n'y a même plus besoin de scanner.)
2. Il choisit **son code** dans la liste, **la semaine** et **le moment**.
3. Un écran lui demande de confirmer : *« P07 — Semaine 1 · Pré. Est-ce bien
   exact ? »*
   Si cette passation existe déjà, un avertissement s'affiche ici.
4. Consignes : mode « ne pas déranger », téléphone à l'horizontale.
5. 12 essais d'entraînement avec « juste » / « faux ».
6. 120 essais de test, une pause après le 60e.
7. *« Merci, c'est terminé. »* Aucun score, aucun temps n'est montré.
8. L'écran indique clairement si les données sont parties.

**Durée** : environ 6 minutes de test, 8 à 10 minutes en tout.

### Si l'écran dit « Ne fermez pas la page et prévenez le coach »

Les réponses sont en sécurité sur le téléphone, elles n'ont simplement pas pu
partir. Dans l'ordre :

1. Vérifie le réseau (Wi-Fi, données mobiles), puis **Réessayer l'envoi**.
2. Si ça ne passe toujours pas, appuie sur **Télécharger le JSON** et
   récupère le fichier (AirDrop, e-mail, câble).
3. Ne ferme la page qu'après ça.

La passation repartira aussi toute seule à la prochaine ouverture de la page
sur ce téléphone, si le réseau est revenu.

---

## 4. Le feu vert : passer du mode test au mode réel

Tant que tu n'as rien fait, **toutes** les passations sont marquées « donnée
d'essai », même si un participant passe le test pour de vrai. Un bandeau
orange le rappelle en haut de l'écran.

Quand tu as fini tes essais et que tu veux démarrer l'étude :

```sql
-- 1) effacer toutes les données d'essai
delete from public.flanker_passations where est_test = true;

-- 2) ouvrir l'étude
update public.flanker_reglages set valeur = 'reel', maj = now() where cle = 'mode';
```

Le bandeau orange disparaît. Pour revenir en arrière (démonstration, nouvelle
mise au point) :

```sql
update public.flanker_reglages set valeur = 'test', maj = now() where cle = 'mode';
```

Les vraies données ne sont jamais touchées par ces commandes.

---

## 5. Les données

### Où elles sont, et qui peut y accéder

- **Où** : dans la base de ton projet d'étude, dans la région que tu as choisie
  à l'étape 1. Supabase héberge sur Amazon Web Services : si tu as pris Paris,
  les données sont sur des serveurs situés en France.
- **Qui** :
  - **toi**, avec le compte de l'étape 4 ;
  - **Supabase**, en tant qu'hébergeur (sous-traitant), et **AWS** derrière lui ;
  - **personne d'autre**. La page publique n'a aucun droit de lecture.
- **Ce qu'elles contiennent** : des codes (`P07`), jamais de nom, d'adresse
  e-mail ou de date de naissance.
- **La correspondance `P07` = telle personne** n'est dans aucune application.
  C'est à toi de la tenir à part et de la protéger.

À vérifier avec ton encadrant : si ton université impose un hébergement
particulier ou un contrat de sous-traitance (DPA) avec l'hébergeur, dis-le-moi
avant d'ouvrir l'étude.

### Les colonnes

Une ligne par essai. Les essais d'entraînement sont conservés eux aussi :
c'est à l'analyse de décider quoi écarter, pas au logiciel.

| Colonne | Contenu |
|---|---|
| `code_participant`, `semaine`, `moment` | L'identification de la passation |
| `groupe` | `milly`, `boutigny` ou `gironville`, recopié depuis la liste des codes |
| `passation_id` | Identifiant unique de la passation |
| `est_test` | 1 = donnée d'essai, 0 = donnée d'étude |
| `doublon_signale` | 1 si une passation identique existait déjà |
| `debut_le`, `fin_le`, `recu_le` | Horodatages |
| `version_test`, `graine` | Version du test, et graine qui permet de rejouer l'ordre exact |
| `phase` | `entrainement` ou `test` |
| `essai`, `bloc` | Numéro de l'essai, moitié 1 ou 2 |
| `type` | `congruent` ou `incongruent` |
| `cible`, `flanqueurs` | Sens de la flèche du milieu, sens des autres |
| `reponse`, `correct` | Bouton touché ; juste ou faux (vide si pas de réponse) |
| `tr_ms` | Temps de réaction en ms, au centième. Vide si pas de réponse |
| `sans_reponse` | 1 si rien n'a été touché en 2000 ms |
| `duree_fixation_ms` | Durée de la croix avant les flèches (400 à 800) |
| `appuis_anticipes` | Appuis avant l'apparition des flèches |
| `page_cachee` | 1 si la page a été quittée pendant cet essai |
| `onset_ms` | Instant d'affichage des flèches depuis le début du test |
| `appareil`, `navigateur`, `plateforme` | Le téléphone utilisé |
| `ecran_largeur`, `ecran_hauteur`, `pixels_par_point`, `largeur_fleches_px` | De quoi estimer la taille réelle des flèches |
| `page_quittee`, `sorties_page`, `ms_hors_page`, `rotations_portrait` | Ce qui a perturbé la passation |

### Un jeu de données pour t'entraîner

`exemple-donnees-simulees.csv` contient 2112 lignes **entièrement inventées
par un programme** : 4 participants fictifs, 2 semaines, pré et post.

Il sert à préparer ton analyse avant d'avoir le moindre participant. Les codes
(`SIM01`…) et la colonne `version_test` (`SIMULATION-NE-PAS-ANALYSER`) le
rappellent sur chaque ligne. **Ces données ne viennent de personne.**

Pour le régénérer : `node outils-flanker/simuler-donnees.js > exemple-donnees-simulees.csv`

---

## 6. Ce qui a été vérifié automatiquement

### L'ordre des essais — 1000 séquences tirées au hasard

- 120 essais, exactement 30 de chacun des 4 types ;
- 15 de chaque type dans chaque moitié de 60 ;
- jamais plus de 3 d'affilée de même congruence, ni du même côté — la suite la
  plus longue observée est bien de 3, donc le plafond est atteint sans être
  dépassé ;
- aucun type n'est poussé vers le début ou la fin (position moyenne 59,5 pour
  les quatre) ;
- même graine → même ordre exactement, donc une passation peut être rejouée ;
- 977 débuts différents sur 1000 : l'ordre change bien à chaque passation ;
- durées de fixation : bornes 400 et 800 atteintes, moyenne 600,0 ms.

Le tirage est **proportionnel au nombre d'essais restants** et non uniforme
entre les types encore disponibles. C'est un détail, mais il compte : le
tirage uniforme surreprésente les séquences alternées.

### La page, dans un navigateur — 11 séries de vérifications

Passation complète jouée de bout en bout, puis :

- 132 essais envoyés (12 + 120), répartition et contraintes d'ordre respectées
  dans les données réellement transmises ;
- un temps de réaction par essai, au centième de ms ;
- essais sans réponse enregistrés avec un temps **vide**, pas un zéro ;
- aucun score ni temps montré au participant ;
- **coupure réseau en plein test** : les 132 essais restent intacts sur le
  téléphone, le message « Ne fermez pas la page et prévenez le coach »
  s'affiche, l'export de sauvegarde reste disponible, et le renvoi passe dès
  que le réseau revient ;
- renvoi automatique d'une passation en attente à la réouverture de la page ;
- clé d'étude : mauvaise clé refusée, clé par QR acceptée puis **effacée de la
  barre d'adresse**, et la clé n'apparaît nulle part dans la page ;
- avertissement de doublon avant de commencer ;
- écran vertical → message « tourne ton téléphone », qui disparaît à la
  rotation.

### La base de données — 9 tentatives d'intrusion

En se faisant passer pour la page publique, toutes refusées **par la base** :

| Tentative | Résultat |
|---|---|
| Lire les passations | refusé |
| Lire les essais | refusé |
| Lire la clé d'étude | refusé |
| Supprimer des essais | refusé |
| Modifier une passation | refusé |
| Ajouter une ligne sans passer par la fonction | refusé |
| Enregistrer avec une mauvaise clé | refusé |
| Demander la liste des codes sans la clé | refusé |
| Appeler la vérification interne de la clé | refusé |

Et sur le chemin normal : code participant inconnu refusé, renvoi après
coupure ne créant pas de doublon, passation en double enregistrée **sans
écraser la première** et signalée, mode test forcé par la base, suppression
des données d'essai sans toucher aux vraies.

---

## 7. À tester à la main, sur un vrai téléphone

Ce que je ne peux pas faire d'ici. **À faire avant la première vraie
passation**, une fois sur iPhone (Safari) et une fois sur Android (Chrome).

### iPhone — Safari

- [ ] Scanner le QR code avec l'appareil photo : la page s'ouvre et l'écran de
      la clé est bien sauté.
- [ ] Tenir en portrait : « Tourne ton téléphone » s'affiche. Tourner : il
      disparaît.
- [ ] Pendant le test, essayer de **zoomer à deux doigts** : rien ne doit bouger.
- [ ] Essayer de **faire défiler** la page pendant le test : rien ne doit bouger.
- [ ] **Double-taper** vite sur un bouton : pas de zoom, pas de sélection de texte.
- [ ] Appuyer longuement sur un bouton : aucun menu « copier / partager ».
- [ ] Laisser le téléphone **sans y toucher pendant 2 minutes** en plein test :
      l'écran doit rester allumé.
- [ ] **Mettre l'app en arrière-plan** puis revenir : le test continue, et la
      colonne `sorties_page` doit valoir au moins 1 dans l'export.
- [ ] **Couper le Wi-Fi et les données** juste avant la fin : le message
      « Ne fermez pas la page et prévenez le coach » doit s'afficher.
      Rallumer, « Réessayer l'envoi » : doit passer.
- [ ] **Télécharger le CSV** depuis la page de fin : vérifier que le fichier
      arrive bien dans Fichiers.
- [ ] Passer en **mode économie d'énergie** et refaire quelques essais :
      vérifier que rien ne se fige.

### Android — Chrome

- [ ] Les mêmes points que ci-dessus.
- [ ] Vérifier que le **plein écran** se déclenche au démarrage du test.
- [ ] Appuyer sur le **bouton retour** du téléphone pendant le test : vérifier
      ce qui se passe et, si ça sort du test, ne pas s'en servir en séance.

### Dans les deux cas, après coup

- [ ] Ouvrir `flanker-export.html`, se connecter, voir la passation apparaître.
- [ ] Exporter le CSV et vérifier qu'il y a bien **120 lignes de test**.
- [ ] Vérifier que la colonne `est_test` vaut **1** (tant que tu n'as pas donné
      le feu vert).
- [ ] Vérifier que la colonne `groupe` est bien remplie, et avec le bon groupe.
- [ ] Ouvrir la liste des codes sur le téléphone : les trois cours doivent
      apparaître comme trois sections distinctes.
- [ ] Vérifier le taux de **bonnes réponses** affiché : ton protocole exclut
      une passation sous 70 %.

### Le test qui compte vraiment

- [ ] **Fais passer le test deux fois de suite à la même personne, sur le même
      téléphone, à 10 minutes d'intervalle.** Les deux temps moyens doivent se
      ressembler. Un écart important signale un problème matériel, pas un effet.

---

## 8. Ce que je n'ai pas pu vérifier

Dit franchement, parce que c'est ce qu'un jury demandera.

**La précision réelle du chronométrage sur ton téléphone.** J'ai vérifié dans
un navigateur sur un ordinateur. Je n'ai mesuré ni iPhone ni Android réels, et
c'est impossible depuis une page web : il faudrait filmer l'écran en caméra
rapide, avec un doigt mécanique.

Ce qu'on sait, et qu'il faut écrire dans ton mémoire :

- Entre le doigt qui touche la vitre et l'instant où le code l'apprend, il
  s'écoule un délai qui dépend du téléphone, **souvent 20 à 80 ms**.
- Ce délai est à peu près **constant pour un téléphone donné**. Il s'ajoute à
  tous les temps d'une même passation.
- **Conséquence** : l'effet Flanker (incongruent − congruent) et les
  comparaisons pré/post sont valables, car le délai se soustrait. Comparer des
  **valeurs absolues** entre deux participants sur deux téléphones différents,
  non.
- **Règle à tenir** : un participant garde **le même téléphone** d'un bout à
  l'autre de l'étude. Le modèle est enregistré à chaque passation : tu pourras
  le vérifier après coup.
- Safari arrondit son horloge à la milliseconde. C'est négligeable devant le
  point précédent.

Autres points non vérifiables d'ici :

- Le comportement exact du **verrouillage automatique** et du **mode économie
  d'énergie** selon les modèles.
- Le **téléchargement de fichiers** sur iOS, qui dépend de la version de Safari.
- La durée pendant laquelle **Safari garde les données locales** : il peut les
  effacer après plusieurs jours sans visite. D'où l'envoi immédiat en fin de
  passation, et l'export de sauvegarde. Ne laisse pas traîner une passation non
  envoyée plus de quelques jours.

---

## 9. Avant la première vraie passation

**Dates à tenir**, d'après ton protocole v3 : protocole figé le 5 février,
validation technique et consentements du 22 au 26 février, familiarisation
du 22 au 25 février selon le groupe. Le Flanker doit donc être testé sur
de vrais téléphones **en janvier**, pas en février.

Ce qui ne relève pas du logiciel, mais sans quoi l'étude ne tient pas :

1. **Un consentement écrit propre à l'étude.** Le consentement RGPD existant
   de l'association couvre « un usage par l'association » : la recherche est
   une autre finalité.
2. **Qui est responsable du traitement** : toi, l'association, ou l'université ?
   En M1 c'est en général l'université. À trancher avec ton encadrant.
3. **Le lien coach–coaché.** Tes participants sont tes clients : écris noir sur
   blanc que refuser ne change rien à leur suivi, et dis-le à l'oral.
4. **L'information des participants** : ce qui est enregistré, où, combien de
   temps, comment demander la suppression.
5. **Une version figée.** Après tes essais, on ne touche plus à `flanker.html`.
   Si une correction devient nécessaire en cours d'étude, le numéro de version
   change et c'est enregistré dans les données, pour que tu puisses en tenir
   compte dans l'analyse.
