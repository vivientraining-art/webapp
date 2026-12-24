-- =====================================================================
--  Migration 18 — Rowing et RDL barre dans le bilan de l'association
--  À exécuter dans Supabase → SQL Editor → New query → Run
--  (la migration 17 doit avoir été exécutée avant)
--
--  Deux de tes quatre ateliers — le rowing et le RDL à la barre —
--  n'apparaissaient nulle part sur bilan-asso.html ni dans le bilan de
--  groupe des adhérents, alors que leurs répétitions sont bien
--  enregistrées à chaque séance. Cette migration les ajoute.
--
--  Un nombre de répétitions ne veut rien dire sans la charge soulevée :
--  la fonction renvoie donc aussi la CHARGE MÉDIANE du groupe pour ces
--  deux ateliers, et le NOMBRE d'adhérents dont la charge a changé entre
--  deux points de test (10 répétitions de plus avec 10 kg de moins n'est
--  pas un progrès).
--
--  Ces adhérents ne sont PAS écartés du calcul : le logiciel compte,
--  l'interprétation reste au coach. Le chiffre est affiché à côté du
--  résultat pour qu'il sache sur quoi il se prononce.
--
--  Ne touche à aucun seuil existant. Sans risque, peut être relancée.
-- =====================================================================

create or replace function public.stats_groupe()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  k_min constant int := 5;   -- en dessous de 5 personnes, rien n'est affiché
  mon_cours text;
  res jsonb;
begin
  if auth.uid() is null then
    raise exception 'connexion requise';
  end if;
  if coalesce((select (valeur ->> 'ouvert')::boolean from public.reglages where cle = 'stats_groupe'), true) = false then
    return jsonb_build_object('ouvert', false);
  end if;
  select cours into mon_cours from public.profiles where id = auth.uid();

  with v as (   -- une valeur par adhérent, point de test et indicateur
    select r.participant_id as uid, p.cours, p.sexe, date_part('year', age(current_date, p.date_naissance))::int as age,
           r.point_de_test as pt, i.cle, i.val, i.cond, i.charge
    from public.protocol_test_results r
    join public.profiles p on p.id = r.participant_id and p.role <> 'coach'
    cross join lateral (
      select 'prehension' as cle, greatest(num_ou_null(r.data ->> 'force_main_gauche_kg'), num_ou_null(r.data ->> 'force_main_droite_kg')) as val, '' as cond, null::numeric as charge
        where r.test_type = 'grip'
      union all
      select 'pompes:' || case when r.data ->> 'pompes_variante' = 'classique' then 'jambes tendues' else coalesce(r.data ->> 'pompes_variante', '?') end,
             num_ou_null(r.data ->> 'pompes_reps'), '', null::numeric where r.test_type = 'pompes'
      union all
      select 'wallsit', num_ou_null(r.data ->> 'wallsit_secondes'),
             case when coalesce(r.data ->> 'wallsit_plafond_atteint', '') = 'true' then 'plafond' else '' end,
             null::numeric where r.test_type = 'wallsit'
      union all
      -- NOUVEAU : rowing barre, répétitions. La charge sert de condition :
      -- un adhérent qui change de charge sort du calcul de progrès.
      select 'rowing_reps', num_ou_null(r.data ->> 'rowing_reps'),
             coalesce(r.data ->> 'rowing_charge_kg', ''),
             num_ou_null(r.data ->> 'rowing_charge_kg') where r.test_type = 'rowing'
      union all
      -- NOUVEAU : RDL barre, répétitions (à ne pas confondre avec le RDL
      -- en 1RM estimé de la séance de force max, qui garde la clé « rdl »).
      select 'rdl_reps', num_ou_null(r.data ->> 'rdl_reps'),
             coalesce(r.data ->> 'rdl_charge_kg', ''),
             num_ou_null(r.data ->> 'rdl_charge_kg') where r.test_type = 'rdl'
      union all
      select 'amrap_tours', num_ou_null(r.data ->> 'amrap_tours_complets'),
             case when coalesce(r.data ->> 'no_impact', '') = 'true' then 'no_impact' else '' end,
             null::numeric
        where r.test_type = 'amrap_cardio' and coalesce(r.data ->> 'duree_min', '10') = '20'
      union all
      select 'amrap_intensite', num_ou_null(r.data ->> 'intensite_pct'), '', null::numeric
        where r.test_type = 'amrap_cardio' and coalesce(r.data ->> 'fc_amrap_valide', 'true') <> 'false'
      union all
      select 'hrr60', num_ou_null(r.data ->> 'hrr60'), '', null::numeric
        where r.test_type = 'rfc' and coalesce(r.data ->> 'valide', 'true') <> 'false'
      union all
      select 'squat', num_ou_null(r.data ->> 'squat_1rm'), '', null::numeric where r.test_type = 'force_max'
      union all
      select 'dc', num_ou_null(r.data ->> 'dc_1rm'), '', null::numeric where r.test_type = 'force_max'
      union all
      select 'rdl', num_ou_null(r.data ->> 'rdl_1rm'), '', null::numeric where r.test_type = 'force_max'
    ) i
    where i.val is not null
  ),
  portee as (   -- chaque valeur compte pour son cours et pour toute l'association
    select 'asso' as scope, v.* from v
    union all
    select 'cours', v.* from v where mon_cours is not null and v.cours = mon_cours
  ),
  gens as (select distinct scope, uid, sexe, age from portee),
  profil as (   -- qui a été testé : effectif, femmes / hommes, âge (à partir de 5 personnes)
    select scope, count(*) as personnes, count(*) filter (where sexe = 'F') as femmes, count(*) filter (where sexe = 'H') as hommes,
           round(avg(age)) as age_moyen, round(stddev_samp(age)) as age_ecart_type
    from gens group by scope having count(*) >= k_min
  ),
  stats as (
    select scope, cle, pt, count(*) as n, round(avg(val), 1) as moyenne, round(stddev_samp(val), 1) as ecart_type,
           -- charge médiane du groupe, pour les ateliers à la barre (null ailleurs)
           round(percentile_cont(0.5) within group (order by charge)::numeric, 1) as charge_mediane
    from portee group by scope, cle, pt having count(*) >= k_min
  ),
  paires as (   -- premier et dernier test de chaque adhérent, pour chaque indicateur
    select scope, uid, cle,
           (array_agg(val order by pt))[1] as v0, (array_agg(val order by pt desc))[1] as v1,
           (array_agg(cond order by pt))[1] as c0, (array_agg(cond order by pt desc))[1] as c1
    from portee where cle <> 'amrap_intensite'
    group by scope, uid, cle having count(*) >= 2
  ),
  evo as (   -- même règle que la vue « Progrès » du coach : variation au-delà de la variabilité normale du test
    select scope, cle, v1 - v0 as d,
           -- charge changée entre les deux points de test : signalé, jamais écarté
           (cle in ('rowing_reps', 'rdl_reps') and c0 <> c1) as charge_changee,
           case when cle = 'hrr60' then 8
                when cle = 'prehension' then greatest(2, abs(v0) * 0.10)
                when cle like 'pompes:%' then greatest(2, abs(v0) * 0.15)
                -- même règle que les pompes : ce sont aussi des répétitions
                when cle in ('rowing_reps', 'rdl_reps') then greatest(2, abs(v0) * 0.15)
                when cle = 'wallsit' then greatest(10, abs(v0) * 0.20)
                when cle = 'amrap_tours' then greatest(1, abs(v0) * 0.08)
                else greatest(2.5, abs(v0) * 0.10) end as seuil
    from paires
    where not (cle = 'wallsit' and c0 = 'plafond')
      and not (cle = 'amrap_tours' and c0 <> c1)
  ),
  evo_agg as (
    select scope, cle, count(*) as n, round(avg(d), 1) as variation_moyenne,
           count(*) filter (where d >= seuil) as progres, count(*) filter (where d <= -seuil) as baisse,
           count(*) filter (where d > -seuil and d < seuil) as stable,
           -- combien de ces personnes ont changé de charge : à toi de juger ce que ça vaut
           count(*) filter (where charge_changee) as charge_changee
    from evo group by scope, cle having count(*) >= k_min
  )
  select jsonb_build_object(
    'ouvert', true, 'mon_cours', mon_cours, 'k_min', k_min, 'calcule_le', now(),
    'profil', coalesce((select jsonb_agg(to_jsonb(g) order by g.scope) from profil g), '[]'::jsonb),
    'stats', coalesce((select jsonb_agg(to_jsonb(s) order by s.scope, s.cle, s.pt) from stats s), '[]'::jsonb),
    'evolution', coalesce((select jsonb_agg(to_jsonb(e) order by e.scope, e.cle) from evo_agg e), '[]'::jsonb)
  ) into res;
  return res;
end;
$$;
revoke all on function public.stats_groupe() from public, anon;
grant execute on function public.stats_groupe() to authenticated;

-- =====================================================================
--  Vérification : les deux nouveaux ateliers sont-ils reconnus ?
-- =====================================================================
select 'Rowing et RDL reconnus par la fonction' as verification,
       (select count(*) from public.protocol_test_results where test_type = 'rowing')::text
         || ' séance(s) de rowing, '
         || (select count(*) from public.protocol_test_results where test_type = 'rdl')::text
         || ' séance(s) de RDL' as details;
