-- =====================================================================
--  Étude Flanker — schéma de la base DÉDIÉE
--
--  ⚠ À exécuter dans le projet Supabase créé SPÉCIALEMENT pour l'étude,
--    PAS dans la base de l'association.
--
--    Dashboard du projet d'étude → SQL Editor → New query → coller → Run.
--
--  Pourquoi une base à part : les participants sont des adhérents. Si les
--  deux jeux de données vivaient dans la même base, une seule requête
--  suffirait à relier « P07 » à un nom et à des résultats physiques. Ici,
--  ce rapprochement est techniquement impossible : cette base ne contient
--  aucun nom, aucune adresse, aucune date de naissance.
--
--  La table de correspondance « P07 = … » reste en dehors de toute
--  application, sous la responsabilité du chercheur.
--
--  Ce script est rejouable : on peut le relancer sans rien casser.
--
--  ┌───────────────────────────────────────────────────────────────┐
--  │  TOUT CE QUE TU DOIS REMPLIR EST DANS LA PARTIE 2.            │
--  │  Deux endroits, pas un de plus :                              │
--  │    • 2.2 — ta clé d'étude                                     │
--  │    • 2.3 — tes effectifs par groupe (trois nombres)           │
--  │  Le reste du fichier ne se touche pas.                        │
--  │                                                               │
--  │  ⚠ N'utilise PAS « remplacer tout » : le texte à remplacer    │
--  │    apparaît aussi dans les vérifications, qui servent         │
--  │    justement à contrôler que tu l'as bien changé.             │
--  └───────────────────────────────────────────────────────────────┘
-- =====================================================================


-- =====================================================================
--  PARTIE 1 — LES TABLES
-- =====================================================================

-- ------------------------------------------------------------------
-- 1.1) Une ligne par passation
--      id : identifiant tiré par le téléphone AVANT l'envoi. C'est lui qui
--      rend les renvois inoffensifs : si le réseau coupe au mauvais moment
--      et que le téléphone renvoie, la passation n'est pas enregistrée
--      deux fois.
--
--      est_test : vrai tant que l'étude n'est pas ouverte (voir 2.1).
--      C'est la base qui en décide, pas le téléphone : impossible de
--      faire passer une donnée d'essai pour une vraie, ou l'inverse.
-- ------------------------------------------------------------------
create table if not exists public.flanker_passations (
  id                  uuid primary key,
  est_test            boolean     not null,
  code_participant    text        not null,
  -- Recopié depuis flanker_codes au moment de l'enregistrement : la page
  -- ne l'envoie pas et ne peut donc pas se tromper. Figé une fois écrit,
  -- même si le groupe du participant était corrigé plus tard.
  groupe              text,
  semaine             smallint    not null check (semaine between 0 and 3),
  moment              text        not null check (moment in ('familiarisation_1', 'familiarisation_2', 'pre', 'post')),
  doublon_signale     boolean     not null default false,
  debut_le            timestamptz not null,
  fin_le              timestamptz not null,
  version_test        text        not null,
  graine              bigint      not null,
  appareil            text,
  navigateur          text,
  plateforme          text,
  ecran_largeur       integer,
  ecran_hauteur       integer,
  pixels_par_point    numeric(4,2),
  largeur_fleches_px  integer,
  page_quittee        boolean     not null default false,
  sorties_page        integer     not null default 0,
  ms_hors_page        integer     not null default 0,
  rotations_portrait  integer     not null default 0,
  recu_le             timestamptz not null default now()
);

create index if not exists flanker_passations_part_idx
  on public.flanker_passations (code_participant, semaine, moment);
create index if not exists flanker_passations_test_idx
  on public.flanker_passations (est_test);

-- ------------------------------------------------------------------
-- 1.2) Une ligne par essai — AUCUN essai n'est filtré ni supprimé.
--      Les essais d'entraînement sont conservés eux aussi : c'est à
--      l'analyse de décider quoi écarter, pas au logiciel.
-- ------------------------------------------------------------------
create table if not exists public.flanker_essais (
  passation_id        uuid     not null references public.flanker_passations (id) on delete cascade,
  phase               text     not null check (phase in ('entrainement', 'test')),
  essai               smallint not null,
  bloc                smallint,
  type                text     not null check (type in ('congruent', 'incongruent')),
  cible               text     not null check (cible in ('gauche', 'droite')),
  flanqueurs          text     not null check (flanqueurs in ('gauche', 'droite')),
  reponse             text              check (reponse in ('gauche', 'droite')),
  correct             boolean,
  tr_ms               numeric(8,2),
  sans_reponse        boolean  not null,
  duree_fixation_ms   integer  not null,
  appuis_anticipes    integer  not null default 0,
  page_cachee         boolean  not null default false,
  onset_ms            numeric(10,2),
  primary key (passation_id, phase, essai)
);

-- ------------------------------------------------------------------
-- 1.3) Réglages et liste des codes participants
--      Ces deux tables ne sont lisibles par PERSONNE depuis le
--      navigateur, dans aucun rôle : seules les fonctions de la partie 3
--      les consultent. La clé d'étude n'apparaît donc jamais dans une
--      page publique.
-- ------------------------------------------------------------------
create table if not exists public.flanker_reglages (
  cle    text primary key,
  valeur text not null,
  maj    timestamptz not null default now()
);

create table if not exists public.flanker_codes (
  code   text primary key check (code ~ '^[A-Za-z0-9_-]{1,20}$'),
  -- Le groupe (créneau) du participant. Il ne change pas pendant l'étude,
  -- donc on le range ici plutôt que de le redemander à chaque séance :
  -- rien à saisir en salle, et aucune erreur d'étiquetage possible.
  -- C'est le groupe qui est enregistré, pas la condition : le carré latin
  -- reste dans ton protocole, donc les données brutes ne disent jamais
  -- « résistance » ou « aérobie », et ton insu est préservé.
  groupe text check (groupe in ('milly', 'boutigny', 'gironville')),
  actif  boolean not null default true
);

-- Rejouable : ajoute les colonnes si les tables existent déjà sans elles.
alter table public.flanker_codes      add column if not exists groupe text;
alter table public.flanker_passations add column if not exists groupe text;
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'flanker_codes_groupe_check') then
    alter table public.flanker_codes
      add constraint flanker_codes_groupe_check
      check (groupe in ('milly', 'boutigny', 'gironville'));
  end if;
end $$;


-- =====================================================================
--  PARTIE 2 — CE QUE TU DOIS RÉGLER
-- =====================================================================

-- ------------------------------------------------------------------
-- 2.1) Mode de l'étude
--      'test' : tout ce qui arrive est marqué « donnée d'essai »,
--               même si un participant passe le test pour de vrai.
--      'reel' : les passations comptent pour l'étude.
--
--      Tant que tu n'as pas donné ton feu vert, laisse 'test'.
--      Pour ouvrir l'étude, une seule ligne à exécuter (voir partie 5).
-- ------------------------------------------------------------------
insert into public.flanker_reglages (cle, valeur) values ('mode', 'test')
on conflict (cle) do nothing;

-- ------------------------------------------------------------------
-- 2.2) TA CLÉ D'ÉTUDE  ←←← À REMPLIR (1 sur 2)
--
--      Remplace METS-TA-CLE-ICI ci-dessous, en gardant les apostrophes.
--      Longue et sans signification : trois mots sans rapport et deux
--      chiffres font l'affaire (ardoise-citron-balise-47).
--
--      Elle n'est écrite nulle part ailleurs : ni dans le dépôt, ni
--      dans une page, ni dans une conversation. Mets-la dans ton
--      gestionnaire de mots de passe tout de suite.
-- ------------------------------------------------------------------
insert into public.flanker_reglages (cle, valeur)
values ('cle_etude', 'METS-TA-CLE-ICI')
-- Si tu relances le script plus tard, ta vraie clé est remplacée par la
-- nouvelle — mais JAMAIS par le texte d'exemple si tu as oublié de le
-- changer. La comparaison porte sur une empreinte, qu'un « remplacer
-- tout » ne peut pas atteindre.
on conflict (cle) do update set valeur = excluded.valeur, maj = now()
  where md5(excluded.valeur) <> 'b6e27b4a989ed37e1dc024619e6f20ac';

-- ------------------------------------------------------------------
-- 2.3) TES EFFECTIFS PAR GROUPE  ←←← À REMPLIR (2 sur 2)
--
--      La première lettre du code dit le groupe :
--        Milly (lundi)        → M01, M02, M03…
--        Boutigny (mardi)     → B01, B02, B03…
--        Gironville (jeudi)   → G01, G02, G03…
--
--      Tu n'as donc aucune liste à tenir : les trois nombres ci-dessous
--      sont tes effectifs (Milly 12, Boutigny 13, Gironville 12).
--      Un code absent de cette table est refusé par la base.
--
--      Mieux vaut coller à l'effectif réel que prendre large : chaque
--      code en trop allonge la liste déroulante du participant, donc
--      augmente le risque qu'il se trompe de code. Si quelqu'un arrive
--      en cours de route, augmente le nombre et relance le script : ça
--      prend trente secondes et rien n'est perdu.
--
--      La lettre révèle le cours, jamais la condition : le carré latin
--      reste dans ton protocole, donc ton insu n'est pas entamé.
--
--      Rejouable : relancer le script avec d'autres nombres ajoute les
--      codes manquants et corrige les groupes, sans toucher aux
--      passations déjà reçues.
--
--      Si quelqu'un change de cours en cours d'étude (ce que ton
--      protocole exclut), corrige-le à la main :
--        update public.flanker_codes set groupe = 'milly' where code = 'B07';
--
--      Pour retirer un code :
--        update public.flanker_codes set actif = false where code = 'M12';
-- ------------------------------------------------------------------
-- Les trois lignes ci-dessous font foi : tout code qui n'en vient pas est
-- désactivé. Sans ça, les codes d'un essai précédent resteraient dans la
-- liste déroulante du participant, et il pourrait choisir l'un d'eux.
with attendus (code, groupe) as (
  select 'M' || lpad(g::text, 2, '0'), 'milly'      from generate_series(1, 12) as g
  union all
  select 'B' || lpad(g::text, 2, '0'), 'boutigny'   from generate_series(1, 13) as g
  union all
  select 'G' || lpad(g::text, 2, '0'), 'gironville' from generate_series(1, 12) as g
),
ajout as (
  insert into public.flanker_codes (code, groupe)
  select a.code, a.groupe from attendus a
  on conflict (code) do update set groupe = excluded.groupe, actif = true
  returning 1
)
update public.flanker_codes c set actif = false
 where c.actif
   and not exists (select 1 from attendus a where a.code = c.code);


-- =====================================================================
--  PARTIE 3 — LES VERROUS
-- =====================================================================

-- ------------------------------------------------------------------
-- 3.1) Row Level Security
--      anon (le téléphone d'un participant) : aucun droit sur aucune
--        table. Il ne peut qu'appeler les trois fonctions du point 3.3,
--        et celles-ci ne font qu'AJOUTER. Lire, modifier ou supprimer
--        est impossible depuis la page publique — ce n'est pas la page
--        qui l'interdit, c'est la base.
--      authenticated (toi, connecté) : lecture seule.
-- ------------------------------------------------------------------
alter table public.flanker_passations enable row level security;
alter table public.flanker_essais     enable row level security;
alter table public.flanker_reglages   enable row level security;
alter table public.flanker_codes      enable row level security;

drop policy if exists flanker_passations_lecture on public.flanker_passations;
create policy flanker_passations_lecture on public.flanker_passations
  for select to authenticated using (true);

drop policy if exists flanker_essais_lecture on public.flanker_essais;
create policy flanker_essais_lecture on public.flanker_essais
  for select to authenticated using (true);

-- Aucune politique sur flanker_reglages ni flanker_codes : donc aucun
-- accès par l'API, dans aucun rôle, pas même connecté.

revoke all on public.flanker_reglages    from anon, authenticated;
revoke all on public.flanker_codes       from anon, authenticated;
revoke all on public.flanker_passations  from anon, authenticated;
revoke all on public.flanker_essais      from anon, authenticated;

grant select on public.flanker_passations to authenticated;
grant select on public.flanker_essais     to authenticated;

-- ------------------------------------------------------------------
-- 3.2) Vérification de la clé, en interne
--      Les paramètres s'appellent « p_… » parce que PostgreSQL confondrait
--      sinon un paramètre nommé « cle » avec la colonne « cle » de la table
--      des réglages, et refuserait d'exécuter la fonction.
--
--      On compare les empreintes md5 plutôt que les textes : deux empreintes
--      font toujours la même longueur, donc le temps de réponse du serveur ne
--      laisse pas deviner la clé caractère par caractère.
-- ------------------------------------------------------------------
create or replace function public.flanker_cle_ok(p_cle text)
returns boolean
language sql
security definer
set search_path = public
as $$
  select p_cle is not null
     -- Tant que la clé d'exemple est en place, rien n'est accepté :
     -- une base mal configurée refuse tout plutôt que d'ouvrir.
     and md5(r.valeur) <> 'b6e27b4a989ed37e1dc024619e6f20ac'
     and md5(p_cle) = md5(r.valeur)
    from public.flanker_reglages r
   where r.cle = 'cle_etude';
$$;

revoke all on function public.flanker_cle_ok(text) from public, anon, authenticated;

-- ------------------------------------------------------------------
-- 3.3a) Contexte de démarrage
--       Donne à la page le mode en cours et la liste des codes
--       autorisés. Exige la clé : sans elle, la page n'apprend rien.
-- ------------------------------------------------------------------
create or replace function public.flanker_contexte(p_cle text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if not coalesce(public.flanker_cle_ok(p_cle), false) then
    raise exception 'cle_invalide';
  end if;

  return jsonb_build_object(
    'mode',  (select r.valeur from public.flanker_reglages r where r.cle = 'mode'),
    -- Le groupe accompagne le code : la page peut ainsi classer la liste
    -- déroulante par cours, pour qu'un participant ne parcoure que la
    -- douzaine de codes du sien. Le groupe ne dit pas la condition.
    'codes', coalesce((select jsonb_agg(jsonb_build_object('code', c.code, 'groupe', c.groupe)
                                        order by c.code)
                         from public.flanker_codes c where c.actif), '[]'::jsonb)
  );
end;
$$;

-- ------------------------------------------------------------------
-- 3.3b) Cette passation existe-t-elle déjà ?
--       Sert à prévenir AVANT de commencer. Ne renvoie qu'un compte,
--       jamais une donnée.
-- ------------------------------------------------------------------
create or replace function public.flanker_deja_passe(
  p_cle text, p_code text, p_semaine integer, p_moment text
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  n    integer;
  test boolean;
begin
  if not coalesce(public.flanker_cle_ok(p_cle), false) then
    raise exception 'cle_invalide';
  end if;

  test := (select r.valeur from public.flanker_reglages r where r.cle = 'mode') = 'test';

  select count(*) into n
    from public.flanker_passations p
   where p.code_participant = p_code
     and p.semaine = p_semaine
     and p.moment  = p_moment
     and p.est_test = test;

  return n;
end;
$$;

-- ------------------------------------------------------------------
-- 3.3c) L'enregistrement d'une passation
--       Un seul aller-retour, tout ou rien : soit la passation ET ses
--       essais sont enregistrés, soit rien ne l'est. Le téléphone reçoit
--       l'identifiant en retour : c'est sa confirmation de réception, et
--       c'est seulement à ce moment-là qu'il s'autorise à oublier.
--
--       Renvoyer deux fois la même passation ne crée pas de doublon et
--       renvoie la même réponse.
--
--       Une passation en double (même code, même semaine, même moment)
--       est quand même enregistrée — perdre une donnée serait pire —
--       mais elle est marquée « doublon_signale » pour que tu la voies.
--       La première n'est jamais écrasée.
-- ------------------------------------------------------------------
create or replace function public.flanker_enregistrer(
  p_cle       text,
  p_passation jsonb,
  p_essais    jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  pid     uuid;
  nb      integer;
  test    boolean;
  v_code  text;
  v_sem   smallint;
  v_mom   text;
  v_grp   text;
  doublon boolean;
  deja    boolean;
begin
  if not coalesce(public.flanker_cle_ok(p_cle), false) then
    raise exception 'cle_invalide';
  end if;

  nb := jsonb_array_length(p_essais);
  if nb is null or nb < 1 or nb > 400 then
    raise exception 'nombre_essais_invalide';
  end if;

  pid    := (p_passation ->> 'id')::uuid;
  v_code := p_passation ->> 'code_participant';
  v_sem  := (p_passation ->> 'semaine')::smallint;
  v_mom  := p_passation ->> 'moment';

  select c.groupe into v_grp
    from public.flanker_codes c where c.code = v_code and c.actif;
  if not found then
    raise exception 'code_participant_inconnu';
  end if;

  test := (select r.valeur from public.flanker_reglages r where r.cle = 'mode') = 'test';

  -- Déjà reçue ? Alors on ne refait rien et on renvoie la même réponse :
  -- un renvoi après une coupure réseau ne doit pas créer de doublon.
  select true, p.doublon_signale into deja, doublon
    from public.flanker_passations p where p.id = pid;

  if coalesce(deja, false) then
    return jsonb_build_object('id', pid, 'est_test', test,
                              'doublon', doublon, 'deja_recue', true);
  end if;

  doublon := exists (
    select 1 from public.flanker_passations p
     where p.code_participant = v_code and p.semaine = v_sem
       and p.moment = v_mom and p.est_test = test
  );

  insert into public.flanker_passations (
    id, est_test, code_participant, groupe, semaine, moment, doublon_signale,
    debut_le, fin_le, version_test, graine,
    appareil, navigateur, plateforme, ecran_largeur, ecran_hauteur, pixels_par_point,
    largeur_fleches_px, page_quittee, sorties_page, ms_hors_page, rotations_portrait
  )
  values (
    pid, test, v_code, v_grp, v_sem, v_mom, doublon,
    (p_passation ->> 'debut_le')::timestamptz,
    (p_passation ->> 'fin_le')::timestamptz,
    p_passation ->> 'version_test',
    (p_passation ->> 'graine')::bigint,
    p_passation ->> 'appareil',
    p_passation ->> 'navigateur',
    p_passation ->> 'plateforme',
    (p_passation ->> 'ecran_largeur')::integer,
    (p_passation ->> 'ecran_hauteur')::integer,
    (p_passation ->> 'pixels_par_point')::numeric,
    (p_passation ->> 'largeur_fleches_px')::integer,
    coalesce((p_passation ->> 'page_quittee')::boolean, false),
    coalesce((p_passation ->> 'sorties_page')::integer, 0),
    coalesce((p_passation ->> 'ms_hors_page')::integer, 0),
    coalesce((p_passation ->> 'rotations_portrait')::integer, 0)
  );

  insert into public.flanker_essais (
    passation_id, phase, essai, bloc, type, cible, flanqueurs,
    reponse, correct, tr_ms, sans_reponse, duree_fixation_ms,
    appuis_anticipes, page_cachee, onset_ms
  )
  select
    pid,
    e ->> 'phase',
    (e ->> 'essai')::smallint,
    (e ->> 'bloc')::smallint,
    e ->> 'type',
    e ->> 'cible',
    e ->> 'flanqueurs',
    e ->> 'reponse',
    (e ->> 'correct')::boolean,
    (e ->> 'tr_ms')::numeric,
    (e ->> 'sans_reponse')::boolean,
    (e ->> 'duree_fixation_ms')::integer,
    coalesce((e ->> 'appuis_anticipes')::integer, 0),
    coalesce((e ->> 'page_cachee')::boolean, false),
    (e ->> 'onset_ms')::numeric
  from jsonb_array_elements(p_essais) as e;

  return jsonb_build_object('id', pid, 'est_test', test,
                            'doublon', doublon, 'deja_recue', false);
end;
$$;

revoke all on function public.flanker_contexte(text)                         from public;
revoke all on function public.flanker_deja_passe(text, text, integer, text)  from public;
revoke all on function public.flanker_enregistrer(text, jsonb, jsonb)        from public;

grant execute on function public.flanker_contexte(text)                        to anon, authenticated;
grant execute on function public.flanker_deja_passe(text, text, integer, text) to anon, authenticated;
grant execute on function public.flanker_enregistrer(text, jsonb, jsonb)       to anon, authenticated;


-- =====================================================================
--  PARTIE 4 — VÉRIFICATIONS (toutes les colonnes « ok » doivent être true)
-- =====================================================================

-- ⚠ L'éditeur SQL de Supabase n'affiche QUE le résultat de la dernière
--   requête. Toutes les vérifications tiennent donc en une seule, pour
--   qu'elles s'affichent ensemble. La colonne « ok » doit dire true
--   partout ; « details » explique quoi regarder si ce n'est pas le cas.

select * from (
  select 1 as n, 'Les 4 tables existent' as verification,
         (count(*) = 4)::text as ok,
         count(*) || ' sur 4' as details
    from information_schema.tables
   where table_schema = 'public'
     and table_name in ('flanker_passations', 'flanker_essais',
                        'flanker_reglages', 'flanker_codes')

  union all
  -- La comparaison porte sur l'empreinte du texte d'exemple, et non sur
  -- le texte lui-même : un « remplacer tout » malheureux ne peut pas
  -- faire mentir cette vérification.
  select 2, 'Ta clé d''étude est en place',
         (md5(valeur) <> 'b6e27b4a989ed37e1dc024619e6f20ac'
            and length(valeur) >= 10)::text,
         case when md5(valeur) = 'b6e27b4a989ed37e1dc024619e6f20ac'
                then 'le texte d''exemple est encore là : partie 2.2'
              when length(valeur) < 10 then 'clé trop courte (moins de 10 signes)'
              else length(valeur) || ' signes' end
    from public.flanker_reglages where cle = 'cle_etude'

  union all
  select 3, 'Chaque code actif a bien un cours',
         (count(*) filter (where groupe is null) = 0)::text,
         count(*) || ' codes au total'
    from public.flanker_codes where actif

  union all
  select 4, 'Effectifs par cours', 'true',
         coalesce(string_agg(groupe || ' ' || n::text, ' · ' order by groupe), 'aucun')
    from (select groupe, count(*) as n from public.flanker_codes
           where actif and groupe is not null group by groupe) x

  union all
  select 5, 'La page publique ne peut pas LIRE les passations',
         (not has_table_privilege('anon', 'public.flanker_passations', 'select'))::text, ''
  union all
  select 6, 'La page publique ne peut pas LIRE les essais',
         (not has_table_privilege('anon', 'public.flanker_essais', 'select'))::text, ''
  union all
  select 7, 'La page publique ne peut pas MODIFIER les essais',
         (not has_table_privilege('anon', 'public.flanker_essais', 'update'))::text, ''
  union all
  select 8, 'La page publique ne peut pas SUPPRIMER les essais',
         (not has_table_privilege('anon', 'public.flanker_essais', 'delete'))::text, ''
  union all
  select 9, 'La page publique ne peut pas LIRE ta clé',
         (not has_table_privilege('anon', 'public.flanker_reglages', 'select'))::text, ''

  union all
  select 10, 'Mode en cours', (valeur = 'test')::text,
         case when valeur = 'test'
              then 'test : rien ne compte pour l''étude, c''est ce qu''il faut'
              else 'RÉEL : l''étude est ouverte' end
    from public.flanker_reglages where cle = 'mode'
) v order by n;


-- =====================================================================
--  PARTIE 5 — LES TROIS COMMANDES DONT TU AURAS BESOIN
--             (à garder sous la main, à exécuter une par une)
-- =====================================================================

-- 5.1) Effacer toutes les données d'essai. Les vraies ne sont pas touchées.
--      delete from public.flanker_passations where est_test = true;

-- 5.2) Ouvrir l'étude pour de vrai. À faire UNE FOIS, après tes tests.
--      Efface d'abord les données d'essai avec 5.1.
--      update public.flanker_reglages set valeur = 'reel', maj = now() where cle = 'mode';

-- 5.3) Revenir en mode test (par exemple pour montrer l'outil à quelqu'un).
--      update public.flanker_reglages set valeur = 'test', maj = now() where cle = 'mode';
