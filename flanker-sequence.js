/* =====================================================================
   Tâche de Flanker à flèches — fabrication de l'ordre des essais.

   Ce fichier est à part pour une raison précise : c'est la partie la plus
   facile à se tromper et la plus difficile à vérifier à l'œil. Isolée ici,
   elle peut être testée toute seule, hors navigateur, sur des milliers de
   séquences (voir le rapport de vérification du guide).

   Les règles appliquées, toutes obligatoires :
     • 120 essais de test, exactement 30 de chacun des 4 types
       (congruent-gauche, congruent-droite, incongruent-gauche,
        incongruent-droite) ;
     • chaque moitié de 60 essais contient exactement 15 de chaque type,
       pour qu'une fatigue ou un relâchement en fin de test touche les
       quatre types de la même façon ;
     • jamais plus de 3 essais d'affilée de même congruence ;
     • jamais plus de 3 essais d'affilée du même côté de réponse ;
     • la contrainte des 3 vaut aussi par-dessus la frontière entre les
       deux moitiés : l'essai 61 tient compte des essais 58 à 60.
     • 12 essais d'entraînement, 3 de chaque type, mêmes contraintes.

   L'ordre est tiré au hasard à chaque passation, mais à partir d'une
   « graine » enregistrée avec les données : en la rejouant, on retrouve
   exactement l'ordre qu'un participant a vu. C'est ce qui rend l'étude
   reproductible.
   ===================================================================== */
(function (global) {
  'use strict';

  /* Générateur pseudo-aléatoire à graine (mulberry32).
     Math.random() ne peut pas être ensemencé : on ne pourrait donc pas
     rejouer une passation. Celui-ci le peut. */
  function tirage(graine) {
    let a = graine >>> 0;
    return function () {
      a = (a + 0x6D2B79F5) >>> 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  const CELLULES = ['cg', 'cd', 'ig', 'id'];
  const MAX_SUITE = 3;

  const congruence = (c) => (c[0] === 'c' ? 'congruent' : 'incongruent');
  const cible      = (c) => (c[1] === 'g' ? 'gauche' : 'droite');

  /* Poser ce type ici créerait-il une suite de plus de 3 ? */
  function interdit(suite, candidat) {
    const n = suite.length;
    if (n < MAX_SUITE) return false;
    const trois = suite.slice(n - MAX_SUITE);
    const memeCongruence = trois.every(c => congruence(c) === congruence(candidat));
    const memeCote       = trois.every(c => cible(c) === cible(candidat));
    return memeCongruence || memeCote;
  }

  /* Tire un type au hasard parmi les possibles, avec une probabilité
     PROPORTIONNELLE au nombre d'essais de ce type qu'il reste à placer.

     Ce détail compte. Tirer uniformément parmi les types encore
     disponibles paraît naturel, mais c'est biaisé : s'il reste 10 essais
     congruents et 1 incongruent, les deux auraient la même chance de
     sortir, et les séquences alternées seraient surreprésentées. Le
     tirage proportionnel, lui, donne un ordre uniformément tiré parmi
     tous les ordres possibles — et, accessoirement, tombe bien plus
     rarement dans une impasse. */
  function tirerPondere(dispo, restant, rnd) {
    let total = 0;
    for (const c of dispo) total += restant[c];
    let r = rnd() * total;
    for (const c of dispo) { r -= restant[c]; if (r <= 0) return c; }
    return dispo[dispo.length - 1];
  }

  /* Construit la suite complète en remplissant les positions une à une.
     Si une position n'offre plus aucun type possible, on revient en
     arrière (« backtracking ») plutôt que de tout recommencer : c'est ce
     qui garantit qu'on trouve toujours une solution, et vite. */
  function construire(parts, rnd) {
    const restant = parts.map(p => Object.assign({}, p));
    const taille  = parts.map(p => CELLULES.reduce((s, c) => s + p[c], 0));
    const total   = taille.reduce((s, n) => s + n, 0);

    const suite  = [];
    const essaye = [];          // types déjà tentés et refusés, par position
    let   pas    = 0;

    const moitieDe = (i) => {
      let reste = i;
      for (let m = 0; m < taille.length; m++) {
        if (reste < taille[m]) return m;
        reste -= taille[m];
      }
      return taille.length - 1;
    };

    while (suite.length < total) {
      if (++pas > 200000) return null;        // sécurité : ne devrait jamais arriver

      const i = suite.length;
      const m = moitieDe(i);
      if (!essaye[i]) essaye[i] = [];

      const possibles = CELLULES.filter(c =>
        restant[m][c] > 0 &&
        essaye[i].indexOf(c) === -1 &&
        !interdit(suite, c)
      );

      if (possibles.length === 0) {
        // Impasse : on défait le dernier choix et on l'interdit là-bas.
        if (i === 0) return null;
        essaye[i] = [];
        const retire = suite.pop();
        restant[moitieDe(i - 1)][retire]++;
        essaye[i - 1].push(retire);
        continue;
      }

      const choisi = tirerPondere(possibles, restant[m], rnd);
      suite.push(choisi);
      restant[m][choisi]--;
    }

    return suite;
  }

  function enEssais(suite, phase, tailles) {
    let debutBloc = 0, bloc = 1;
    const bornes = [];
    for (const t of tailles) { bornes.push([debutBloc, debutBloc + t, bloc++]); debutBloc += t; }

    return suite.map((c, i) => {
      const b = bornes.find(([d, f]) => i >= d && i < f);
      const ct = cible(c);
      return {
        phase: phase,
        essai: i + 1,
        bloc: b ? b[2] : 1,
        type: congruence(c),
        cible: ct,
        flanqueurs: congruence(c) === 'congruent' ? ct : (ct === 'gauche' ? 'droite' : 'gauche')
      };
    });
  }

  /* 120 essais de test : 2 moitiés de 60, 15 de chaque type par moitié. */
  function sequenceTest(graine) {
    const rnd = tirage(graine);
    for (let tentative = 0; tentative < 50; tentative++) {
      const suite = construire([
        { cg: 15, cd: 15, ig: 15, id: 15 },
        { cg: 15, cd: 15, ig: 15, id: 15 }
      ], rnd);
      if (suite) return enEssais(suite, 'test', [60, 60]);
    }
    throw new Error('sequence_test_impossible');
  }

  /* 12 essais d'entraînement : 3 de chaque type. */
  function sequenceEntrainement(graine) {
    const rnd = tirage(graine ^ 0x9E3779B9);
    for (let tentative = 0; tentative < 50; tentative++) {
      const suite = construire([{ cg: 3, cd: 3, ig: 3, id: 3 }], rnd);
      if (suite) return enEssais(suite, 'entrainement', [12]);
    }
    throw new Error('sequence_entrainement_impossible');
  }

  /* Durée de la croix de fixation : un entier tiré entre 400 et 800 ms
     inclus. Le hasard empêche le participant d'anticiper l'apparition
     des flèches, ce qui gonflerait artificiellement les temps rapides. */
  function dureeFixation(rnd) {
    return 400 + Math.floor(rnd() * 401);
  }

  /* Contrôle indépendant d'une séquence : réutilisé par les tests
     automatiques ET au démarrage de chaque passation, pour qu'une
     séquence non conforme ne puisse jamais être présentée. */
  function verifier(essais, attenduParType, nbMoities) {
    const pbs = [];
    const total = attenduParType * 4;

    if (essais.length !== total) pbs.push('total ' + essais.length + ' au lieu de ' + total);

    const cle = (e) => (e.type === 'congruent' ? 'c' : 'i') + (e.cible === 'gauche' ? 'g' : 'd');
    const compte = {};
    CELLULES.forEach(c => { compte[c] = 0; });
    essais.forEach(e => { compte[cle(e)]++; });
    CELLULES.forEach(c => {
      if (compte[c] !== attenduParType) pbs.push(c + ' : ' + compte[c] + ' au lieu de ' + attenduParType);
    });

    if (nbMoities > 1) {
      const parMoitie = total / nbMoities, parTypeMoitie = attenduParType / nbMoities;
      for (let m = 0; m < nbMoities; m++) {
        const tranche = essais.slice(m * parMoitie, (m + 1) * parMoitie);
        const cm = {}; CELLULES.forEach(c => { cm[c] = 0; });
        tranche.forEach(e => { cm[cle(e)]++; });
        CELLULES.forEach(c => {
          if (cm[c] !== parTypeMoitie) {
            pbs.push('moitié ' + (m + 1) + ', ' + c + ' : ' + cm[c] + ' au lieu de ' + parTypeMoitie);
          }
        });
      }
    }

    let suiteC = 1, suiteCote = 1;
    for (let i = 1; i < essais.length; i++) {
      suiteC    = essais[i].type  === essais[i - 1].type  ? suiteC + 1 : 1;
      suiteCote = essais[i].cible === essais[i - 1].cible ? suiteCote + 1 : 1;
      if (suiteC > MAX_SUITE)    pbs.push('essai ' + (i + 1) + ' : ' + suiteC + ' ' + essais[i].type + 's d\'affilée');
      if (suiteCote > MAX_SUITE) pbs.push('essai ' + (i + 1) + ' : ' + suiteCote + ' fois « ' + essais[i].cible + ' » d\'affilée');
    }

    essais.forEach((e, i) => {
      const attendu = e.type === 'congruent' ? e.cible : (e.cible === 'gauche' ? 'droite' : 'gauche');
      if (e.flanqueurs !== attendu) pbs.push('essai ' + (i + 1) + ' : flanqueurs incohérents');
    });

    return { ok: pbs.length === 0, problemes: pbs };
  }

  const API = { tirage, sequenceTest, sequenceEntrainement, dureeFixation, verifier, MAX_SUITE };

  if (typeof module !== 'undefined' && module.exports) module.exports = API;
  global.FLANKER_SEQUENCE = API;
})(typeof window !== 'undefined' ? window : globalThis);
