/* =====================================================================
   Fabrique un CSV de données SIMULÉES, au format exact de l'export.

   À quoi ça sert : préparer et tester ton analyse (R, JASP, Excel…)
   avant d'avoir le moindre participant, et vérifier que les colonnes
   sont bien celles que tu attends.

   ⚠ Ces données sont INVENTÉES par un programme. Elles ne viennent
   d'aucune personne réelle et ne doivent jamais être analysées comme
   des résultats. Les codes participants (SIM01…) et la colonne
   version_test le rappellent sur chaque ligne.

   Usage :  node outils-flanker/simuler-donnees.js > simule.csv
   ===================================================================== */
const SEQ = require('../flanker-sequence.js');

const N_PARTICIPANTS = 4;
const SEMAINES = [0, 1];
const MOMENTS = ['pre', 'post'];
const MARQUE = 'SIMULATION-NE-PAS-ANALYSER';
const GROUPES = ['milly', 'boutigny', 'gironville'];

/* Mêmes colonnes que l'export de flanker-export.html. */
const COLONNES = [
  'code_participant', 'groupe', 'semaine', 'moment', 'passation_id', 'est_test', 'doublon_signale',
  'debut_le', 'fin_le', 'recu_le', 'version_test', 'graine',
  'phase', 'essai', 'bloc', 'type', 'cible', 'flanqueurs',
  'reponse', 'correct', 'tr_ms', 'sans_reponse',
  'duree_fixation_ms', 'appuis_anticipes', 'page_cachee', 'onset_ms',
  'appareil', 'navigateur', 'plateforme', 'ecran_largeur', 'ecran_hauteur',
  'pixels_par_point', 'largeur_fleches_px',
  'page_quittee', 'sorties_page', 'ms_hors_page', 'rotations_portrait'
];

/* Temps de réaction tiré dans une loi log-normale : la forme habituelle
   des temps de réaction humains, étalée vers la droite. */
function trSimule(rnd, moyenne, etalement) {
  let u = 0, v = 0;
  while (u === 0) u = rnd();
  while (v === 0) v = rnd();
  const normale = Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v);
  return Math.exp(Math.log(moyenne) + etalement * normale);
}

function champ(v) {
  if (v === null || v === undefined) return '';
  if (typeof v === 'boolean') return v ? '1' : '0';
  const s = String(v);
  return /[",;\n\r]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
}

const APPAREILS = [
  ['Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) Safari/604.1', 'Safari 17.4', 'iPhone', 390, 844, 3],
  ['Mozilla/5.0 (Linux; Android 14; Pixel 7) Chrome/124.0.0.0 Mobile Safari/537.36', 'Chrome 124', 'Android', 412, 915, 2.63]
];

const lignes = [COLONNES.join(',')];
let depart = Date.parse('2026-01-12T18:30:00Z');

for (let p = 1; p <= N_PARTICIPANTS; p++) {
  const code = 'SIM' + String(p).padStart(2, '0');
  const app = APPAREILS[(p - 1) % APPAREILS.length];
  const groupe = GROUPES[(p - 1) % GROUPES.length];
  // Chaque participant a son niveau de base et sa sensibilité au conflit.
  const base = 430 + p * 25;
  const effetFlanker = 45 + p * 8;

  for (const semaine of SEMAINES) {
    for (const moment of MOMENTS) {
      const graine = (p * 1000 + semaine * 10 + (moment === 'pre' ? 1 : 2)) >>> 0;
      const rnd = SEQ.tirage(graine);
      const essais = SEQ.sequenceEntrainement(graine).concat(SEQ.sequenceTest(graine));
      const id = 'simulee-' + code.toLowerCase() + '-s' + semaine + '-' + moment;

      depart += 86400000;
      const debut = new Date(depart);
      const fin = new Date(depart + 6 * 60000);

      // Un entraînement un peu plus lent, et un léger gain après la séance.
      const gain = moment === 'post' ? -12 : 0;
      let horloge = 0;

      essais.forEach(e => {
        horloge += SEQ.dureeFixation(rnd);
        const onset = horloge;
        const lent = e.phase === 'entrainement' ? 60 : 0;
        const moyenne = base + gain + lent + (e.type === 'incongruent' ? effetFlanker : 0);

        let tr = trSimule(rnd, moyenne, 0.22);
        let reponse, correct, sansReponse = false;

        // Quelques décrochages d'attention, comme il s'en produit en vrai :
        // de quoi vérifier que ton analyse sait traiter les essais vides.
        if (rnd() < 0.006) tr = 2000 + rnd() * 500;

        if (tr > 2000) {                       // trop lent : aucune réponse
          tr = null; reponse = null; correct = null; sansReponse = true;
          horloge += 2000;
        } else {
          // Quelques erreurs, plus fréquentes quand les flèches se contredisent.
          const risque = e.type === 'incongruent' ? 0.075 : 0.025;
          correct = rnd() > risque;
          reponse = correct ? e.cible : (e.cible === 'gauche' ? 'droite' : 'gauche');
          if (!correct) tr *= 0.9;             // les erreurs sont souvent plus rapides
          horloge += tr;
        }
        horloge += 500;

        const donnees = {
          code_participant: code, groupe: groupe, semaine: semaine, moment: moment,
          passation_id: id, est_test: true, doublon_signale: false,
          debut_le: debut.toISOString(), fin_le: fin.toISOString(), recu_le: fin.toISOString(),
          version_test: MARQUE, graine: graine,
          phase: e.phase, essai: e.essai, bloc: e.bloc,
          type: e.type, cible: e.cible, flanqueurs: e.flanqueurs,
          reponse: reponse, correct: correct,
          tr_ms: tr === null ? null : Math.round(tr * 100) / 100,
          sans_reponse: sansReponse,
          duree_fixation_ms: SEQ.dureeFixation(rnd),
          appuis_anticipes: rnd() < 0.02 ? 1 : 0,
          page_cachee: false,
          onset_ms: Math.round(onset * 100) / 100,
          appareil: app[0], navigateur: app[1], plateforme: app[2],
          ecran_largeur: app[3], ecran_hauteur: app[4], pixels_par_point: app[5],
          largeur_fleches_px: 640,
          page_quittee: false, sorties_page: 0, ms_hors_page: 0, rotations_portrait: 0
        };
        lignes.push(COLONNES.map(c => champ(donnees[c])).join(','));
      });
    }
  }
}

process.stdout.write('\ufeff' + lignes.join('\r\n') + '\r\n');
