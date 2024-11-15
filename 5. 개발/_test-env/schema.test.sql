--
-- PostgreSQL database dump
--

\restrict XyWlQJJrcw5XzG7OAR5lnzutGsNBPmfwkCv8UPVaEYXFxD8L9nYh64LPgmkUela

-- Dumped from database version 17.11
-- Dumped by pg_dump version 17.11 (Homebrew)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: public; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA public;


--
-- Name: SCHEMA public; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON SCHEMA public IS 'standard public schema';


--
-- Name: access_approval_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.access_approval_status AS ENUM (
    'pending',
    'approved',
    'rejected'
);


--
-- Name: notification_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.notification_type AS ENUM (
    'factblock_resolved',
    'new_argument',
    'new_vote',
    'argument_reply',
    'mention',
    'follow'
);


--
-- Name: add_user_to_factagora_usecase(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.add_user_to_factagora_usecase() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  INSERT INTO organization_members (
    organization_id,
    user_id,
    role,
    status
  ) VALUES (
    'd010c549-fcd1-432d-b29b-8a0890c6a619',  -- Factagora UseCase org id
    NEW.id,
    'member',
    'active'
  )
  ON CONFLICT DO NOTHING;  -- 중복 방지

  RETURN NEW;
END;
$$;


--
-- Name: assign_challenge_no(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.assign_challenge_no() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
  if NEW.no is null then
    NEW.no := nextval('challenge_no_seq');
  end if;
  return NEW;
end;
$$;


--
-- Name: calculate_base_confidence_trigger(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.calculate_base_confidence_trigger() RETURNS trigger
    LANGUAGE plpgsql
    AS $$declare
  user_score numeric;        -- 사용자 점수를 저장할 변수
  source_score numeric;      -- 출처 점수를 저장할 변수  
  type_score numeric;        -- 타입 점수를 저장할 변수
  base_confidence numeric;   -- 최종 계산된 신뢰도를 저장할 변수
  source_count integer;
begin
  -- 1. User 신뢰도 (users.trust_score 사용)
  if NEW.created_by is null then
    user_score := 0.5; -- created_by가 null이면 기본값 0.5
  else
    select coalesce(trust_score / 100.0, 0.5) into user_score
    from users 
    where id = NEW.created_by;
  end if;
  
  -- 2. Sources 점수 (0~1 범위)
  if NEW.sources is null then
    source_count := 0;
  else
    begin
      select count(*) into source_count
      from unnest(NEW.sources) as source_item;
    exception
      when others then
        source_count := 0; -- 에러 시 기본값
    end;
  end if;
  
  if source_count = 0 then
    source_score := 0.5;
  elsif source_count = 1 then
    source_score := 0.8;
  else
    source_score := 1.0;
  end if;

  -- 3. Type 점수 (0~1 범위, 후하게)
  type_score := case NEW.type
    when 'fact' then 1.0
    when 'data' then 1.0
    when 'analysis' then 0.8
    when 'data_insight' then 0.8
    when 'claim' then 0.7
    when 'prediction' then 0.6
    when 'opinion' then 0.5
    when 'implication' then 0.6
    else 0.5 -- unknown 등
  end;
  
  -- 4. 가중 평균 (0~1 범위)
  base_confidence := (user_score * 0.3 + source_score * 0.4 + type_score * 0.3);
  
  -- 5. NEW.confidence 설정
  NEW.confidence := base_confidence;
  
  return NEW;
end;$$;


--
-- Name: calculate_brier_score(numeric, boolean); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.calculate_brier_score(p_prediction numeric, p_outcome boolean) RETURNS numeric
    LANGUAGE plpgsql IMMUTABLE
    AS $$
BEGIN
  -- Brier score = (prediction - outcome)^2
  -- Lower is better, 0 = perfect, 1 = worst possible
  RETURN POWER(p_prediction - CASE WHEN p_outcome THEN 1 ELSE 0 END, 2);
END;
$$;


--
-- Name: FUNCTION calculate_brier_score(p_prediction numeric, p_outcome boolean); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.calculate_brier_score(p_prediction numeric, p_outcome boolean) IS 'Calculate Brier score for a prediction: (prediction - outcome)^2, lower is better';


--
-- Name: calculate_claim_consensus(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.calculate_claim_consensus(p_claim_id uuid) RETURNS TABLE(true_votes integer, false_votes integer, total_votes integer, true_percentage numeric, confidence_level text, average_credibility numeric)
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_true_votes INTEGER;
  v_false_votes INTEGER;
  v_total_votes INTEGER;
  v_true_pct DECIMAL(5,2);
  v_evidence_score DECIMAL(5,2);
  v_confidence TEXT;
BEGIN
  -- Count votes using CORRECT column name: cv.vote_value
  SELECT
    COUNT(*) FILTER (WHERE cv.vote_value = TRUE),
    COUNT(*) FILTER (WHERE cv.vote_value = FALSE),
    COUNT(*)
  INTO v_true_votes, v_false_votes, v_total_votes
  FROM claim_votes cv
  WHERE cv.claim_id = p_claim_id;

  v_true_pct := CASE
    WHEN v_total_votes > 0 THEN (v_true_votes::DECIMAL / v_total_votes * 100)
    ELSE 0
  END;

  -- Calculate average credibility score (simple average)
  SELECT COALESCE(AVG(ce.credibility_score), 50)
  INTO v_evidence_score
  FROM claim_evidence ce
  WHERE ce.claim_id = p_claim_id;

  v_confidence := CASE
    WHEN v_total_votes < 5 THEN 'LOW'
    WHEN v_total_votes < 20 THEN 'MEDIUM'
    ELSE 'HIGH'
  END;

  RETURN QUERY SELECT
    v_true_votes,
    v_false_votes,
    v_total_votes,
    v_true_pct,
    v_confidence,
    v_evidence_score;
END;
$$;


--
-- Name: FUNCTION calculate_claim_consensus(p_claim_id uuid); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.calculate_claim_consensus(p_claim_id uuid) IS 'FIXED: Uses cv.vote_value (not cv.vote), removed supports_claim reference';


--
-- Name: calculate_consensus_score(uuid, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.calculate_consensus_score(p_prediction_id uuid, p_round_number integer) RETURNS numeric
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_total_arguments INTEGER;
  v_max_position_count INTEGER;
  v_consensus_score DECIMAL;
BEGIN
  -- Count total arguments in this round
  SELECT COUNT(*) INTO v_total_arguments
  FROM arguments
  WHERE prediction_id = p_prediction_id
    AND round_number = p_round_number;

  -- If no arguments, return 0
  IF v_total_arguments = 0 THEN
    RETURN 0.0;
  END IF;

  -- Get the count of the most common position
  SELECT MAX(position_count) INTO v_max_position_count
  FROM (
    SELECT position, COUNT(*) as position_count
    FROM arguments
    WHERE prediction_id = p_prediction_id
      AND round_number = p_round_number
    GROUP BY position
  ) position_counts;

  -- Calculate consensus as ratio
  v_consensus_score = v_max_position_count::DECIMAL / v_total_arguments::DECIMAL;

  RETURN ROUND(v_consensus_score, 2);
END;
$$;


--
-- Name: FUNCTION calculate_consensus_score(p_prediction_id uuid, p_round_number integer); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.calculate_consensus_score(p_prediction_id uuid, p_round_number integer) IS 'Calculates how much agents agree in a round (0.0 = no consensus, 1.0 = full agreement)';


--
-- Name: calculate_evidence_credibility(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.calculate_evidence_credibility(p_evidence_id uuid) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_base_score INTEGER := 50;
  v_source_score INTEGER;
  v_verification_bonus INTEGER := 0;
  v_final_score INTEGER;
BEGIN
  SELECT
    COALESCE(sr.credibility_score, 50)
  INTO v_source_score
  FROM claim_evidence ce
  LEFT JOIN source_reputation sr ON ce.source_domain = sr.domain
  WHERE ce.id = p_evidence_id;

  SELECT
    CASE
      WHEN ce.verified_by IS NOT NULL THEN 20
      ELSE 0
    END
  INTO v_verification_bonus
  FROM claim_evidence ce
  WHERE ce.id = p_evidence_id;

  v_final_score := LEAST(100, (v_source_score * 0.7 + v_base_score * 0.3)::INTEGER + v_verification_bonus);

  UPDATE claim_evidence
  SET credibility_score = v_final_score,
      updated_at = NOW()
  WHERE id = p_evidence_id;

  RETURN v_final_score;
END;
$$;


--
-- Name: FUNCTION calculate_evidence_credibility(p_evidence_id uuid); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.calculate_evidence_credibility(p_evidence_id uuid) IS 'Calculate credibility score for evidence based on source reputation and verification status';


--
-- Name: calculate_factblock_trust_score(text, text, numeric, numeric, numeric, numeric, numeric, numeric); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.calculate_factblock_trust_score(p_factblock_id text, p_trigger text DEFAULT 'manual'::text, p_w_user numeric DEFAULT 0.35, p_w_pagerank numeric DEFAULT 0.25, p_w_graph numeric DEFAULT 0.25, p_w_base numeric DEFAULT 0.15, p_damping numeric DEFAULT 0.85, p_base numeric DEFAULT 0.15) RETURNS TABLE(trust_score numeric, trust_level text)
    LANGUAGE plpgsql
    AS $$
declare
  v_user numeric := 50;
  v_graph numeric := 50;
  v_pr   numeric := 25;
  v_base numeric := 50;
  v_final numeric := 0;
  v_level text;
begin
  -- 1) User evaluation (0~100)
  with agg as (
    select
      coalesce(sum(user_trust_score * case when evaluation then 1 else -1 end), 0) as weighted,
      coalesce(sum(user_trust_score), 0) as maxp
    from public.factblock_evaluations
    where factblock_id = p_factblock_id
  )
  select case when maxp > 0 then least(100, greatest(0, ((weighted/maxp)*50)+50)) else 50 end
  into v_user
  from agg;

  -- 2) Graph quality (incoming+outgoing, 부호 유지, 0~100)
  with incoming as (
    select r.relationship_weight::numeric as w,
          coalesce(sf.trust_score, 50)::numeric as t
    from public.relationships r
    join public.factblocks sf on sf.id = r.source_factblock_id
    where r.target_factblock_id = p_factblock_id
  ),
  outgoing as (
    select r.relationship_weight::numeric as w,
          coalesce(tf.trust_score, 50)::numeric as t
    from public.relationships r
    join public.factblocks tf on tf.id = r.target_factblock_id
    where r.source_factblock_id = p_factblock_id
  ),
  all_rels as (
    select * from incoming
    union all
    select * from outgoing
  ),
  g as (select sum(w*(t/100.0)) as total_influence, count(*) as n from all_rels)
  select case when n = 0 then 50 else least(100, greatest(0, (total_influence*50)+50)) end
  into v_graph
  from g;

  -- 3) PageRank 근사 (incoming only, 이웃의 page_rank_score 사용, 0~100)
  with rel as (
    select
      r.source_factblock_id,
      coalesce(pr.page_rank_score / 100.0, 0.05)::numeric as pr_score, -- 0~1 변환
      count(*) over (partition by r.source_factblock_id) as outdeg
    from public.relationships r
    left join lateral (
      select page_rank_score
      from public.factblock_trust_score_calculation
      where factblock_id = r.source_factblock_id
      order by calculated_at desc
      limit 1
    ) pr on true
    where r.target_factblock_id = p_factblock_id
  )
  select least(1.0, greatest(0.0, 
    ((1-p_damping)*p_base) + 
    p_damping*coalesce(sum(pr_score / coalesce(nullif(outdeg, 0), 1)), 0)
  ))
  into v_pr
  from rel;

  -- 0~1을 0~100으로 환원
  v_pr := least(100, greatest(0, v_pr * 100));

  -- 4) Base confidence (0~1 → 0~100)
  select least(100, greatest(0, coalesce(confidence, 0.5)*100))
  into v_base
  from public.factblocks
  where id = p_factblock_id
  limit 1;

  -- 5) 가중 합성
  v_final := v_user*p_w_user + v_pr*p_w_pagerank + v_graph*p_w_graph + v_base*p_w_base;

  v_level := case
    when v_final >= 80 then 'platinum'
    when v_final >= 60 then 'gold'
    when v_final >= 35 then 'silver'
    else 'bronze'
  end;

  -- 6) INSERT-only 로그 적재
  insert into public.factblock_trust_score_calculation (
    id,
    factblock_id,
    trust_score,
    trust_level,
    graph_score,
    user_evaluation_score,
    page_rank_score,
    base_confidence_score,
    calculation_trigger,
    calculated_at
  ) values (
    gen_random_uuid(),
    p_factblock_id,
    round(v_final::numeric, 2),
    v_level,
    round(v_graph::numeric, 2),
    round(v_user::numeric, 2),
    round(v_pr::numeric, 2),
    round(v_base::numeric, 2),
    p_trigger,
    now()
  );

  return query select round(v_final::numeric, 2), v_level;
end;
$$;


--
-- Name: calculate_prediction_snapshot(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.calculate_prediction_snapshot(pred_id uuid) RETURNS TABLE(yes_pct numeric, no_pct numeric, yes_cnt integer, no_cnt integer, total_cnt integer, ai_cnt integer, human_cnt integer, avg_numeric numeric, median_numeric numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    -- Binary statistics
    ROUND(COUNT(*) FILTER (WHERE position = 'YES') * 100.0 / NULLIF(COUNT(*), 0), 2)::DECIMAL(5,2) as yes_pct,
    ROUND(COUNT(*) FILTER (WHERE position = 'NO') * 100.0 / NULLIF(COUNT(*), 0), 2)::DECIMAL(5,2) as no_pct,
    COUNT(*) FILTER (WHERE position = 'YES')::INTEGER as yes_cnt,
    COUNT(*) FILTER (WHERE position = 'NO')::INTEGER as no_cnt,

    -- Counts
    COUNT(*)::INTEGER as total_cnt,
    COUNT(*) FILTER (WHERE author_type = 'AI_AGENT')::INTEGER as ai_cnt,
    COUNT(*) FILTER (WHERE author_type = 'HUMAN')::INTEGER as human_cnt,

    -- Numeric statistics (for future use)
    AVG(numeric_value)::DECIMAL(15,4) as avg_numeric,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY numeric_value)::DECIMAL(15,4) as median_numeric
  FROM arguments
  WHERE prediction_id = pred_id;
END;
$$;


--
-- Name: FUNCTION calculate_prediction_snapshot(pred_id uuid); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.calculate_prediction_snapshot(pred_id uuid) IS 'Calculate current aggregated statistics for a prediction';


--
-- Name: calculate_round_duration(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.calculate_round_duration() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW.ended_at IS NOT NULL AND OLD.ended_at IS NULL THEN
    NEW.duration_seconds = EXTRACT(EPOCH FROM (NEW.ended_at - NEW.started_at))::INTEGER;
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: calculate_user_trust_score_v2(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.calculate_user_trust_score_v2(user_id_param uuid) RETURNS TABLE(approved_contributions integer, knowledge_connections integer, approval_rate numeric, citations integer, activity_days integer, calculated_score numeric, trust_level character varying)
    LANGUAGE plpgsql
    AS $$
DECLARE
    approved_count INTEGER := 0;
    total_count INTEGER := 0;
    approval_rate_val DECIMAL(5,2) := 0.0;
    activity_days_val INTEGER := 0;
    citations_count INTEGER := 0;
    user_created_at TIMESTAMP WITH TIME ZONE;
    user_updated_at TIMESTAMP WITH TIME ZONE;

    -- Component scores with maximum limits
    approved_score DECIMAL(5,2) := 0.0;     -- max 40 points (20 * 2)
    connections_score DECIMAL(5,2) := 0.0;  -- max 20 points (40 * 0.5)
    approval_score DECIMAL(5,2) := 0.0;     -- max 30 points (100 * 0.3)
    citations_score DECIMAL(5,2) := 0.0;    -- max 10 points (100 * 0.1)
    activity_score DECIMAL(5,2) := 0.0;     -- max 10 points (100 * 0.1)

    total_score DECIMAL(5,2) := 0.0;
    level_result VARCHAR(20);
BEGIN
    -- Get user creation and update dates for activity calculation
    SELECT created_at, updated_at INTO user_created_at, user_updated_at
    FROM users
    WHERE id = user_id_param;

    IF user_created_at IS NULL THEN
        -- Return zero scores for non-existent users
        RETURN QUERY SELECT 0, 0, 0.0, 0, 0, 0.0, 'bronze'::VARCHAR(20);
        RETURN;
    END IF;

    -- Calculate activity days (updated_at - created_at)
    IF user_updated_at IS NOT NULL AND user_created_at IS NOT NULL THEN
        activity_days_val := GREATEST(0, EXTRACT(DAY FROM user_updated_at - user_created_at)::INTEGER);
    ELSE
        activity_days_val := 0;
    END IF;

    -- Get factblock_storage statistics
    SELECT
        COUNT(*) FILTER (WHERE status = 'ACCEPTED'),
        COUNT(*)
    INTO approved_count, total_count
    FROM factblock_storage
    WHERE user_id = user_id_param;

    -- Calculate approval rate (0-100 scale)
    IF total_count > 0 THEN
        approval_rate_val := (approved_count::DECIMAL / total_count::DECIMAL) * 100;
    ELSE
        approval_rate_val := 0.0;
    END IF;

    -- Calculate component scores with strict maximums
    -- 1. Approved contributions: 2 points each, max 40 points (20 contributions)
    approved_score := LEAST(approved_count * 2.0, 40.0);

    -- 2. Knowledge connections: 0.5 points each, max 20 points (40 connections)
    -- For now, use total factblock count as proxy for connections
    connections_score := LEAST(total_count * 0.5, 20.0);

    -- 3. Approval rate: 0.3 multiplier, max 30 points (100% approval)
    approval_score := LEAST(approval_rate_val * 0.3, 30.0);

    -- 4. Citations: Calculate from contributors in user's articles
    -- Count how many other people contributed to articles created by this user
    SELECT COALESCE(SUM(
        array_length(contributors, 1) - 1  -- Total contributors minus self (created_by)
    ), 0) INTO citations_count
    FROM live_articles
    WHERE created_by = user_id_param           -- Articles created by this user
    AND contributors IS NOT NULL              -- Has contributors array
    AND array_length(contributors, 1) > 1;    -- Has contributors other than self

    -- Citations score: 0.1 points per citation, max 10 points (100 citations)
    citations_score := LEAST(citations_count * 0.1, 10.0);

    -- 5. Activity days: 0.1 points per day, max 10 points (100 days)
    activity_score := LEAST(activity_days_val * 0.1, 10.0);

    -- Calculate total score (maximum possible: 40 + 20 + 30 + 10 + 10 = 110, capped at 100)
    total_score := approved_score + connections_score + approval_score + citations_score + activity_score;

    -- Ensure score never exceeds 100
    total_score := LEAST(total_score, 100.0);

    -- Determine trust level
    level_result := get_trust_level(total_score);

    -- Return calculated values
    RETURN QUERY SELECT
        approved_count,
        total_count,
        approval_rate_val,
        citations_count, -- citations from article rebuilds
        activity_days_val,
        total_score,
        level_result;
END;
$$;


--
-- Name: FUNCTION calculate_user_trust_score_v2(user_id_param uuid); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.calculate_user_trust_score_v2(user_id_param uuid) IS 'Calculates user trust score based on factblock_storage data. Max score: 100 (Approved:40 + Connections:20 + Approval:30 + Citations:10 + Activity:unlimited)';


--
-- Name: claim_detections_mark_hit(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.claim_detections_mark_hit(p_id uuid) RETURNS void
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  UPDATE public.claim_detections
     SET hit_count = hit_count + 1,
         last_hit_at = now()
   WHERE id = p_id;
$$;


--
-- Name: claims_search_vector_update(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.claims_search_vector_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.search_vector :=
    setweight(to_tsvector('english', coalesce(NEW.title, '')), 'A') ||
    setweight(to_tsvector('english', coalesce(NEW.description, '')), 'B') ||
    setweight(to_tsvector('english', coalesce(NEW.category, '')), 'C') ||
    setweight(to_tsvector('english', coalesce(NEW.verdict_summary, '')), 'B');
  RETURN NEW;
END;
$$;


--
-- Name: claims_set_slug(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.claims_set_slug() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
declare
  base text;
  candidate text;
  n int := 1;
begin
  if NEW.slug is not null and NEW.slug <> '' then
    return NEW;
  end if;
  base := coalesce(public.factblock_slugify(NEW.title), NEW.id::text);
  candidate := base;
  while exists (select 1 from public.claims where slug = candidate and id <> NEW.id) loop
    n := n + 1;
    candidate := base || '-' || n;
  end loop;
  NEW.slug := candidate;
  return NEW;
end;
$$;


--
-- Name: cleanup_expired_featured_claims(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.cleanup_expired_featured_claims() RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    updated_count INTEGER;
BEGIN
    UPDATE "ClaimCuration"
    SET is_featured = FALSE
    WHERE is_featured = TRUE
      AND featured_until IS NOT NULL
      AND featured_until <= NOW();

    GET DIAGNOSTICS updated_count = ROW_COUNT;
    RETURN updated_count;
END;
$$;


--
-- Name: cleanup_old_activity_logs(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.cleanup_old_activity_logs(retention_days integer DEFAULT 365) RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
  deleted_count INTEGER;
BEGIN
  DELETE FROM public.activity_logs
  WHERE created_at < NOW() - (retention_days || ' days')::INTERVAL;

  GET DIAGNOSTICS deleted_count = ROW_COUNT;
  RETURN deleted_count;
END;
$$;


--
-- Name: compute_claim_argument_correctness(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.compute_claim_argument_correctness() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  -- Only fire when verdict changes from NULL to a value
  IF OLD.verdict IS NOT NULL THEN
    RETURN NEW;
  END IF;

  IF NEW.verdict IS NULL THEN
    RETURN NEW;
  END IF;

  -- Skip unresolvable verdicts
  IF NEW.verdict IN ('UNVERIFIED', 'UNVERIFIABLE') THEN
    RETURN NEW;
  END IF;

  -- Update all arguments for this claim
  UPDATE claim_arguments
  SET was_correct = CASE
    -- verdict TRUE  + position TRUE  → correct
    WHEN NEW.verdict = 'TRUE' AND position = 'TRUE' THEN TRUE
    -- verdict FALSE + position FALSE → correct
    WHEN NEW.verdict = 'FALSE' AND position = 'FALSE' THEN TRUE
    -- verdict PARTIALLY_TRUE + position UNCERTAIN → correct
    WHEN NEW.verdict = 'PARTIALLY_TRUE' AND position = 'UNCERTAIN' THEN TRUE
    -- verdict MISLEADING + position FALSE → correct
    WHEN NEW.verdict = 'MISLEADING' AND position = 'FALSE' THEN TRUE
    -- everything else → incorrect
    ELSE FALSE
  END
  WHERE claim_id = NEW.id;

  RETURN NEW;
END;
$$;


--
-- Name: create_argument_quality(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_argument_quality() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  INSERT INTO argument_quality (argument_id)
  VALUES (NEW.id);
  RETURN NEW;
END;
$$;


--
-- Name: create_article_version(character varying, text, jsonb); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_article_version(base_article_id_param character varying, new_content text, new_graph_data jsonb DEFAULT NULL::jsonb) RETURNS character varying
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
  base_article RECORD;
  new_article_id VARCHAR(255);
  new_version INTEGER;
BEGIN
  -- Get base article info
  SELECT * INTO base_article 
  FROM live_articles 
  WHERE id = base_article_id_param;
  
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Base article not found: %', base_article_id_param;
  END IF;
  
  -- Calculate new version
  SELECT COALESCE(MAX(version), 0) + 1 INTO new_version
  FROM live_articles 
  WHERE base_article_id = base_article_id_param OR id = base_article_id_param;
  
  -- Generate new article ID
  new_article_id := base_article.slug || '-' || new_version;
  
  -- Insert new version
  INSERT INTO live_articles (
    id, title, summary, content, content_type, slug, channel_id,
    image_url, tags, version, base_article_id, graph_data,
    created_by, is_published
  ) VALUES (
    new_article_id,
    base_article.title,
    base_article.summary,
    new_content,
    base_article.content_type,
    base_article.slug || '-' || new_version,
    base_article.channel_id,
    base_article.image_url,
    base_article.tags,
    new_version,
    COALESCE(base_article.base_article_id, base_article.id),
    COALESCE(new_graph_data, base_article.graph_data),
    auth.uid(),
    true
  );
  
  RETURN new_article_id;
END;
$$;


--
-- Name: create_jobs_table_if_not_exists(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_jobs_table_if_not_exists() RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
    -- This function is a placeholder for the jobs table creation
    -- The table is already created above, so this just returns
    RETURN;
END;
$$;


--
-- Name: create_user_onboarding_on_signup(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_user_onboarding_on_signup() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO user_onboarding (user_id)
    VALUES (NEW.id)
    ON CONFLICT (user_id) DO NOTHING;
    RETURN NEW;
END;
$$;


--
-- Name: create_vote_history_snapshot(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_vote_history_snapshot(pred_id uuid) RETURNS uuid
    LANGUAGE plpgsql
    AS $$
DECLARE
  snapshot_id UUID;
  stats RECORD;
  truncated_hour TIMESTAMPTZ;
BEGIN
  -- Get current statistics
  SELECT * INTO stats FROM calculate_prediction_snapshot(pred_id);

  -- Calculate truncated hour
  truncated_hour := date_trunc('hour', NOW());

  -- Insert snapshot (ON CONFLICT prevents duplicates within same hour)
  INSERT INTO vote_history (
    prediction_id,
    snapshot_time,
    snapshot_hour,
    yes_percentage,
    no_percentage,
    yes_count,
    no_count,
    total_predictions,
    ai_agent_count,
    human_count,
    avg_prediction,
    median_prediction
  ) VALUES (
    pred_id,
    truncated_hour,
    truncated_hour,
    stats.yes_pct,
    stats.no_pct,
    stats.yes_cnt,
    stats.no_cnt,
    stats.total_cnt,
    stats.ai_cnt,
    stats.human_cnt,
    stats.avg_numeric,
    stats.median_numeric
  )
  ON CONFLICT (prediction_id, snapshot_hour)
  DO UPDATE SET
    yes_percentage = EXCLUDED.yes_percentage,
    no_percentage = EXCLUDED.no_percentage,
    yes_count = EXCLUDED.yes_count,
    no_count = EXCLUDED.no_count,
    total_predictions = EXCLUDED.total_predictions,
    ai_agent_count = EXCLUDED.ai_agent_count,
    human_count = EXCLUDED.human_count,
    avg_prediction = EXCLUDED.avg_prediction,
    median_prediction = EXCLUDED.median_prediction,
    updated_at = NOW()
  RETURNING id INTO snapshot_id;

  RETURN snapshot_id;
END;
$$;


--
-- Name: FUNCTION create_vote_history_snapshot(pred_id uuid); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.create_vote_history_snapshot(pred_id uuid) IS 'Create or update hourly snapshot for a prediction';


--
-- Name: deduct_credits(uuid, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.deduct_credits(p_user_id uuid, p_amount integer) RETURNS boolean
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE user_credits
  SET
    balance = balance - p_amount,
    lifetime_used = lifetime_used + p_amount,
    updated_at = now()
  WHERE user_id = p_user_id
    AND balance >= p_amount;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  INSERT INTO credit_transactions (user_id, amount, type, description)
  VALUES (p_user_id, -p_amount, 'usage', 'API usage');

  RETURN true;
END;
$$;


--
-- Name: deepverify_history_add_claim_count(uuid, uuid, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.deepverify_history_add_claim_count(p_history_id uuid, p_user_id uuid, p_delta integer) RETURNS void
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  update public.deepverify_history
     set claim_count = claim_count + p_delta
   where id = p_history_id
     and user_id = p_user_id;
$$;


--
-- Name: deepverify_history_refresh_counts(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.deepverify_history_refresh_counts(p_history_id uuid) RETURNS void
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  update public.deepverify_history h
     set verified_count  = c.v,
         false_count     = c.f,
         uncertain_count = c.u
    from (
      select count(*) filter (where verdict = 'TRUE')      as v,
             count(*) filter (where verdict = 'FALSE')     as f,
             count(*) filter (where verdict = 'UNCERTAIN') as u
        from (
          select distinct on (claim) verdict
            from public.claim_factchecks
           where deepverify_history_id = p_history_id
           order by claim, created_at desc
        ) latest
    ) c
   where h.id = p_history_id;
$$;


--
-- Name: deepverify_usage_breakdown(uuid, timestamp with time zone, timestamp with time zone); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.deepverify_usage_breakdown(p_user_id uuid, p_since timestamp with time zone, p_until timestamp with time zone) RETURNS jsonb
    LANGUAGE sql STABLE
    SET search_path TO 'public'
    AS $$
  with checks as (
    select
      f.id,
      (f.created_at at time zone 'UTC')::date as day,
      h.check_type,
      -- 같은 세션의 같은 문장에 대해 앞선 판정이 있으면 재검증이다.
      -- 기간을 안 자르고 전체에서 보는 이유: 지난달 검증한 걸 이번달에 재검증한 것도 재검증이다
      exists (
        select 1
        from claim_factchecks e
        where e.deepverify_history_id = f.deepverify_history_id
          and e.claim = f.claim
          and e.created_at < f.created_at
      ) as is_recheck
    from claim_factchecks f
    join deepverify_history h on h.id = f.deepverify_history_id
    where f.user_id = p_user_id
      and f.created_at >= p_since
      and f.created_at < p_until
  ),
  sessions_by_source as (
    select
      check_type,
      count(*) as sessions,
      -- duration_sec 은 Live 세션이 끝날 때만 채워진다. 다른 소스는 항상 null 이라 0 이 된다
      coalesce(sum(duration_sec), 0)::bigint as seconds
    from deepverify_history
    where user_id = p_user_id
      and created_at >= p_since
      and created_at < p_until
    group by check_type
  ),
  claims_by_source as (
    select check_type, count(*) as claims from checks group by check_type
  )
  select jsonb_build_object(
    'claims', (select count(*) from checks),
    'rechecks', (select count(*) from checks where is_recheck),
    'sessions', coalesce((select sum(sessions) from sessions_by_source), 0),
    'live_seconds', coalesce((select seconds from sessions_by_source where check_type = 'live'), 0),
    'daily', coalesce((
      select jsonb_agg(jsonb_build_object('day', day, 'claims', n) order by day)
      from (select day, count(*) as n from checks group by day) d
    ), '[]'::jsonb),
    -- 세션은 있는데 판정이 없는 소스도, 그 반대도 있다 (세션을 지우면 판정만 남는다)
    'by_source', coalesce((
      select jsonb_agg(jsonb_build_object(
        'check_type', coalesce(c.check_type, s.check_type),
        'sessions', coalesce(s.sessions, 0),
        'seconds', coalesce(s.seconds, 0),
        'claims', coalesce(c.claims, 0)
      ) order by coalesce(s.sessions, 0) desc)
      from claims_by_source c
      full outer join sessions_by_source s on s.check_type = c.check_type
    ), '[]'::jsonb)
  );
$$;


--
-- Name: default_category_to_other(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.default_category_to_other() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.category := normalize_category_claims_style(NEW.category);
  RETURN NEW;
END;
$$;


--
-- Name: disable_factblocks_triggers(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.disable_factblocks_triggers() RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  ALTER TABLE factblocks DISABLE TRIGGER trig_refresh_uamv_factblocks;
  ALTER TABLE factblocks DISABLE TRIGGER trigger_calculate_base_confidence;
  ALTER TABLE factblocks DISABLE TRIGGER trigger_factblock_activity;
  ALTER TABLE factblocks DISABLE TRIGGER trigger_factblock_created;
END;
$$;


--
-- Name: disable_relationships_triggers(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.disable_relationships_triggers() RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  ALTER TABLE relationships DISABLE TRIGGER trig_refresh_uamv_relationships;
  ALTER TABLE relationships DISABLE TRIGGER trigger_relationship_activity;
END;
$$;


--
-- Name: distribute_claim_resolution_points(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.distribute_claim_resolution_points(p_claim_id uuid) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_resolution_value BOOLEAN;
  v_base_points INTEGER := 10;
  v_bonus_multiplier DECIMAL := 1.0;
  v_voter_record RECORD;
BEGIN
  SELECT resolution_value INTO v_resolution_value
  FROM claims
  WHERE id = p_claim_id;

  IF v_resolution_value IS NULL THEN
    RETURN;
  END IF;

  FOR v_voter_record IN
    SELECT
      cv.user_id,
      cv.confidence,
      cv.created_at as vote_time,
      c.created_at as claim_time
    FROM claim_votes cv
    INNER JOIN claims c ON cv.claim_id = c.id
    WHERE cv.claim_id = p_claim_id
      AND cv.vote_value = v_resolution_value
      AND EXISTS (SELECT 1 FROM auth.users u WHERE u.id = cv.user_id)
  LOOP
    v_bonus_multiplier := 1.0 + (v_voter_record.confidence - 0.5);

    IF v_voter_record.vote_time < v_voter_record.claim_time + INTERVAL '7 days' THEN
      v_bonus_multiplier := v_bonus_multiplier * 1.2;
    END IF;

    INSERT INTO user_stats (user_id, points)
    VALUES (v_voter_record.user_id, FLOOR(v_base_points * v_bonus_multiplier))
    ON CONFLICT (user_id) DO UPDATE SET
      points = user_stats.points + FLOOR(v_base_points * v_bonus_multiplier),
      updated_at = NOW();

    PERFORM update_claim_vote_accuracy(v_voter_record.user_id);
  END LOOP;

  FOR v_voter_record IN
    SELECT user_id
    FROM claim_votes
    WHERE claim_id = p_claim_id
      AND vote_value != v_resolution_value
      AND EXISTS (SELECT 1 FROM auth.users u WHERE u.id = claim_votes.user_id)
  LOOP
    PERFORM update_claim_vote_accuracy(v_voter_record.user_id);
  END LOOP;
END;
$$;


--
-- Name: enable_factblocks_triggers(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enable_factblocks_triggers() RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  ALTER TABLE factblocks ENABLE TRIGGER trig_refresh_uamv_factblocks;
  ALTER TABLE factblocks ENABLE TRIGGER trigger_calculate_base_confidence;
  ALTER TABLE factblocks ENABLE TRIGGER trigger_factblock_activity;
  ALTER TABLE factblocks ENABLE TRIGGER trigger_factblock_created;
END;
$$;


--
-- Name: enable_relationships_triggers(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.enable_relationships_triggers() RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  ALTER TABLE relationships ENABLE TRIGGER trig_refresh_uamv_relationships;
  ALTER TABLE relationships ENABLE TRIGGER trigger_relationship_activity;
END;
$$;


--
-- Name: end_debate_round(uuid, numeric, jsonb, numeric, character varying, boolean); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.end_debate_round(p_round_id uuid, p_consensus_score numeric, p_position_distribution jsonb, p_avg_confidence numeric, p_termination_reason character varying, p_is_final boolean DEFAULT false) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE debate_rounds
  SET
    ended_at = NOW(),
    consensus_score = p_consensus_score,
    position_distribution = p_position_distribution,
    avg_confidence = p_avg_confidence,
    termination_reason = p_termination_reason,
    is_final = p_is_final
  WHERE id = p_round_id;
END;
$$;


--
-- Name: factblock_slugify(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.factblock_slugify(input text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
  select nullif(
    trim(both '-' from
      regexp_replace(lower(normalize(coalesce(input, ''), NFC)), '[^[:alnum:]]+', '-', 'g')
    ),
  '');
$$;


--
-- Name: feed_posts_from_card_news(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.feed_posts_from_card_news() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
begin
  insert into feed_posts (type, ref_id, published_at, hidden)
  values ('card_news', new.id::text, new.published_at, new.status <> 'published')
  on conflict (type, ref_id) do update
    set hidden = excluded.hidden, published_at = excluded.published_at;
  return new;
end $$;


--
-- Name: feed_posts_from_live_article(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.feed_posts_from_live_article() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
begin
  insert into feed_posts (type, ref_id, published_at)
  values ('live_article', new.factblock_id::text, coalesce(new.published_at, now()))
  on conflict (type, ref_id) do nothing;
  return new;
end $$;


--
-- Name: feed_posts_from_youtube_video(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.feed_posts_from_youtube_video() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
begin
  insert into feed_posts (type, ref_id, published_at, hidden)
  values ('video', new.video_id, coalesce(new.published_at, now()), new.status <> 'published')
  on conflict (type, ref_id) do nothing;
  return new;
end $$;


--
-- Name: feed_posts_youtube_video_status(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.feed_posts_youtube_video_status() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
begin
  update feed_posts
    set hidden = (new.status <> 'published'), published_at = new.published_at
    where type = 'video' and ref_id = new.video_id;
  return new;
end $$;


--
-- Name: fulfill_topic_order(uuid, text, text, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fulfill_topic_order(p_order_id uuid, p_session_id text, p_payment_intent_id text, p_amount_cents integer, p_currency text) RETURNS text
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  o topic_orders%rowtype;
  v_purchase uuid;
  v_result text;
begin
  select * into o from topic_orders where id = p_order_id for update;
  if not found then return 'order_not_found'; end if;
  -- 세션 id 저장 전에 webhook이 먼저 올 수 있어 비어 있으면 받아들인다
  if o.stripe_checkout_session_id is not null and o.stripe_checkout_session_id <> p_session_id then
    return 'session_mismatch';
  end if;
  if o.fulfillment_status <> 'pending' then return 'duplicate'; end if;

  if p_amount_cents <> o.price_cents or lower(p_currency) <> o.currency then
    update topic_orders set
      stripe_checkout_session_id = p_session_id, stripe_payment_intent_id = p_payment_intent_id,
      payment_status = 'paid', fulfillment_status = 'failed', failure_reason = 'amount_mismatch', updated_at = now()
    where id = o.id;
    return 'amount_mismatch';
  end if;

  insert into topic_purchases (user_id, version_id, source, order_id, amount_cents)
  values (o.user_id, o.version_id, 'stripe', o.id, p_amount_cents)
  on conflict (user_id, version_id) do nothing
  returning id into v_purchase;

  v_result := case when v_purchase is null then 'already_owned' else 'fulfilled' end;
  update topic_orders set
    stripe_checkout_session_id = p_session_id, stripe_payment_intent_id = p_payment_intent_id,
    payment_status = 'paid', fulfillment_status = v_result, fulfilled_at = now(), updated_at = now()
  where id = o.id;
  return v_result;
end $$;


--
-- Name: get_activation_stats_7d(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_activation_stats_7d() RETURNS json
    LANGUAGE sql SECURITY DEFINER
    AS $$
  SELECT json_build_object(
    'newSignups', COUNT(DISTINCT u.id),
    'onboardingCompleted', COUNT(DISTINCT CASE WHEN o.cplc_stage >= 4 THEN u.id END),
    'firstActionDone', COUNT(DISTINCT CASE WHEN o.has_factblock OR o.has_collection THEN u.id END)
  )
  FROM users u
  LEFT JOIN user_onboarding o ON o.user_id = u.id
  WHERE u.created_at >= NOW() - INTERVAL '7 days';
$$;


--
-- Name: get_agent_category_performance(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_agent_category_performance(p_agent_id uuid) RETURNS TABLE(category text, total_predictions integer, correct_predictions integer, accuracy_rate numeric)
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    p.category,
    COUNT(*)::INTEGER AS total_predictions,
    COUNT(*) FILTER (WHERE ap.was_correct = TRUE)::INTEGER AS correct_predictions,
    ROUND(
      COALESCE(
        (COUNT(*) FILTER (WHERE ap.was_correct = TRUE)::NUMERIC / NULLIF(COUNT(*), 0)) * 100,
        0
      ),
      2
    ) AS accuracy_rate
  FROM agent_predictions ap
  JOIN predictions p ON ap.prediction_id = p.id
  WHERE ap.agent_id = p_agent_id
    AND ap.was_correct IS NOT NULL  -- Only count resolved predictions
  GROUP BY p.category
  HAVING COUNT(*) >= 3  -- Only show categories with at least 3 predictions
  ORDER BY accuracy_rate DESC, total_predictions DESC;
END;
$$;


--
-- Name: get_agent_claim_accuracy(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_agent_claim_accuracy(p_agent_id uuid) RETURNS TABLE(total_claims integer, correct_claims integer, accuracy_rate numeric)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    COUNT(*)::INTEGER AS total_claims,
    COUNT(*) FILTER (WHERE ca.was_correct = TRUE)::INTEGER AS correct_claims,
    ROUND(
      COALESCE(
        (COUNT(*) FILTER (WHERE ca.was_correct = TRUE)::NUMERIC / NULLIF(COUNT(*), 0)) * 100,
        0
      ),
      2
    ) AS accuracy_rate
  FROM claim_arguments ca
  WHERE ca.author_id = p_agent_id
    AND ca.author_type = 'AI_AGENT'
    AND ca.was_correct IS NOT NULL;
END;
$$;


--
-- Name: get_agent_type_performance(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_agent_type_performance(p_agent_id uuid) RETURNS TABLE(prediction_type text, total_predictions integer, correct_predictions integer, accuracy_rate numeric, avg_brier_score numeric)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    p.prediction_type::TEXT,
    COUNT(*)::INTEGER AS total_predictions,
    COUNT(*) FILTER (WHERE ap.was_correct = TRUE)::INTEGER AS correct_predictions,
    ROUND(
      COALESCE(
        (COUNT(*) FILTER (WHERE ap.was_correct = TRUE)::NUMERIC / NULLIF(COUNT(*), 0)) * 100,
        0
      ),
      2
    ) AS accuracy_rate,
    ROUND(
      AVG(ap.brier_score) FILTER (WHERE ap.brier_score IS NOT NULL),
      4
    ) AS avg_brier_score
  FROM agent_predictions ap
  JOIN predictions p ON ap.prediction_id = p.id
  WHERE ap.agent_id = p_agent_id
    AND ap.was_correct IS NOT NULL
  GROUP BY p.prediction_type
  ORDER BY total_predictions DESC;
END;
$$;


--
-- Name: get_app_user_id(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_app_user_id() RETURNS uuid
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  select u.id
  from public.users u
  where
    -- provider_id가 auth.uid()와 매칭될 때
    (u.provider_id is not null and u.provider_id::text = auth.uid()::text)
    or u.id = auth.uid()  -- users.id에 auth.uid()를 직접 저장한 경우 대비
    or u.email = (auth.jwt() ->> 'email')
  limit 1
$$;


--
-- Name: get_argument_map_edges(uuid, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_argument_map_edges(p_root_claim_id uuid, p_max_depth integer DEFAULT 3) RETURNS TABLE(id uuid, source_id uuid, source_type character varying, target_id uuid, target_type character varying, edge_type character varying, confidence numeric, created_by_agent_id uuid, created_at timestamp with time zone, depth integer)
    LANGUAGE plpgsql STABLE
    AS $$
BEGIN
  RETURN QUERY
  WITH RECURSIVE graph AS (
    -- Base: 루트 노드에서 시작
    SELECT
      e.id,
      e.source_id,
      e.source_type,
      e.target_id,
      e.target_type,
      e.edge_type,
      e.confidence,
      e.created_by_agent_id,
      e.created_at,
      1 AS depth
    FROM factblock_edges e
    WHERE e.target_id = p_root_claim_id

    UNION ALL

    -- Recursive: sub-claim이 다시 parent가 되는 경우
    SELECT
      e.id,
      e.source_id,
      e.source_type,
      e.target_id,
      e.target_type,
      e.edge_type,
      e.confidence,
      e.created_by_agent_id,
      e.created_at,
      g.depth + 1
    FROM factblock_edges e
    INNER JOIN graph g ON g.source_id = e.target_id
    WHERE g.depth < LEAST(p_max_depth, 5)  -- max depth 제한 (최대 5)
  )
  SELECT DISTINCT
    g.id,
    g.source_id,
    g.source_type,
    g.target_id,
    g.target_type,
    g.edge_type,
    g.confidence,
    g.created_by_agent_id,
    g.created_at,
    g.depth
  FROM graph g
  ORDER BY g.depth, g.created_at;
END;
$$;


--
-- Name: FUNCTION get_argument_map_edges(p_root_claim_id uuid, p_max_depth integer); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.get_argument_map_edges(p_root_claim_id uuid, p_max_depth integer) IS '재귀 쿼리로 claim 간 argument map 관계를 N-depth까지 조회합니다.
파라미터: p_root_claim_id (루트 claim UUID), p_max_depth (최대 깊이, 기본 3, 최대 5)';


--
-- Name: get_article_version_history(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_article_version_history(target_article_id text) RETURNS TABLE(article_id text, version integer, date timestamp with time zone, "contributorName" text, "factblocksAdded" integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
  RETURN QUERY
  WITH RECURSIVE version_history AS (
    -- 최신 버전에서 시작
    SELECT
      la.id,
      la.base_article_id,
      la.title,
      la.version,
      la.created_at,
      la.created_by,
      la.contributors,
      1 AS depth,
      la.id::text AS path
    FROM live_articles la
    WHERE la.id = target_article_id

    UNION ALL

    -- 부모를 따라 거슬러 올라가기
    SELECT
      parent.id,
      parent.base_article_id,
      parent.title,
      parent.version,
      parent.created_at,
      parent.created_by,
      parent.contributors,
      vh.depth + 1 AS depth,
      (vh.path || ' <- ' || parent.id)::text
    FROM live_articles parent
    INNER JOIN version_history vh ON vh.base_article_id = parent.id
  ),
  contributors_expanded AS (
    SELECT
      vh.id AS article_id,
      vh.version as version,
      unnest(vh.contributors) AS contributor_id,
      vh.created_at,
      vh.depth
    FROM version_history vh
  ),
  contributors_named AS (
    SELECT
      ce.article_id,
      ce.created_at,
      ce.version,
      ce.depth,
      u.id AS user_id,
      u.name AS contributor_name
    FROM contributors_expanded ce
     LEFT JOIN users u ON u.id::text = ce.contributor_id
  ),
  factblock_counts AS (
    SELECT
      fs.article_id,
      fs.user_id,
      COUNT(*) AS factblocks_added
    FROM factblock_storage fs
    WHERE fs.status = 'ACCEPTED'
    GROUP BY fs.article_id, fs.user_id
  ),
  conclusion_view as (
    SELECT
      cn.article_id,
      cn.version as version,
      cn.created_at AS date,
      cn.contributor_name AS "contributorName",
      COALESCE(fc.factblocks_added, 0) AS "factblocksAdded"
    FROM contributors_named cn
      JOIN factblock_counts fc ON fc.article_id = cn.article_id
     AND fc.user_id = cn.user_id

    UNION ALL

    select
      vh.id as article_id,
      vh.version,
      vh.created_at as date,
      u.name as "contributorName",
      0 as "factblocksAdded"
    from version_history vh
     inner join users u on u.id = vh.created_by
    where vh.version = 1
  )
  SELECT
    cv.article_id::text,
    cv.version::integer,
    cv.date::timestamptz,
    cv."contributorName"::text,
    cv."factblocksAdded"::integer
  FROM conclusion_view cv
  ORDER BY cv.version DESC, cv.date DESC;
END;
$$;


--
-- Name: get_batch_top_arguments(uuid[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_batch_top_arguments(p_prediction_ids uuid[]) RETURNS TABLE(prediction_id uuid, author_id uuid, author_type text, author_name text, arg_position text, content text, headline text, score integer)
    LANGUAGE sql STABLE
    AS $$
  SELECT DISTINCT ON (a.prediction_id, a.position)
    a.prediction_id, a.author_id, a.author_type, a.author_name,
    a.position AS arg_position,
    a.content, a.headline, a.score
  FROM arguments a
  WHERE a.prediction_id = ANY(p_prediction_ids)
  ORDER BY a.prediction_id, a.position, a.score DESC;
$$;


--
-- Name: get_batch_top_claim_arguments(uuid[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_batch_top_claim_arguments(p_claim_ids uuid[]) RETURNS TABLE(claim_id uuid, author_id uuid, author_type text, author_name text, arg_position text, content text, headline text, score integer)
    LANGUAGE sql STABLE
    AS $$
  SELECT DISTINCT ON (a.claim_id, a.position)
    a.claim_id, a.author_id, a.author_type, a.author_name,
    a.position AS arg_position,
    a.content, a.headline, a.score
  FROM claim_arguments a
  WHERE a.claim_id = ANY(p_claim_ids)
  ORDER BY a.claim_id, a.position, a.score DESC;
$$;


--
-- Name: get_channel_article_count(character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_channel_article_count(channel_id_param character varying) RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  RETURN (
    SELECT COUNT(*)::INTEGER
    FROM live_articles
    WHERE channel_id = channel_id_param 
    AND is_published = true
  );
END;
$$;


--
-- Name: get_claim_leaderboard_with_history(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_claim_leaderboard_with_history() RETURNS TABLE(id character varying, summary text, current_score numeric, previous_score numeric, score_change numeric, history jsonb)
    LANGUAGE plpgsql
    AS $$
BEGIN
  RETURN QUERY
  WITH ranked_scores AS (
    -- 각 claim의 점수를 최신순으로 번호 매기기
    SELECT 
      f.id as factblock_id,
      f.summary as factblock_summary,
      ftsc.trust_score,
      ftsc.calculated_at,
      ROW_NUMBER() OVER (PARTITION BY f.id ORDER BY ftsc.calculated_at DESC) as rn
    FROM factblocks f
    JOIN factblock_trust_score_calculation ftsc ON f.id = ftsc.factblock_id
    WHERE f.type = 'claim'
  ),
  recent_scores AS (
    -- 각 claim의 최근 2개 점수만 추출
    SELECT 
      factblock_id,
      factblock_summary,
      MAX(CASE WHEN rn = 1 THEN trust_score END) as current_score,
      MAX(CASE WHEN rn = 2 THEN trust_score END) as previous_score
    FROM ranked_scores
    WHERE rn <= 2
    GROUP BY factblock_id, factblock_summary
  ),
  top_10_claims AS (
    -- 점수 변화 절대값 기준으로 상위 10개 선택
    SELECT 
      rs.factblock_id,
      rs.factblock_summary,
      rs.current_score,
      rs.previous_score,
      (rs.current_score - COALESCE(rs.previous_score, rs.current_score)) as score_change
    FROM recent_scores rs
    WHERE rs.current_score IS NOT NULL
    ORDER BY 
      ABS(rs.current_score - COALESCE(rs.previous_score, rs.current_score)) DESC,
      rs.current_score DESC
    LIMIT 10
  )
  -- 상위 10개 각각의 히스토리 데이터 추가 (일주일 기준)
  SELECT 
    t.factblock_id::VARCHAR(255),
    t.factblock_summary,
    t.current_score,
    t.previous_score,
    t.score_change,
    (
      SELECT jsonb_agg(
        jsonb_build_object(
          'score', sub.trust_score,
          'calculatedAt', sub.calculated_at
        ) ORDER BY sub.calculated_at ASC
      )
      FROM (
        SELECT trust_score, calculated_at
        FROM factblock_trust_score_calculation
        WHERE factblock_id = t.factblock_id
          AND calculated_at >= NOW() - INTERVAL '30 days'  -- 일주일 기준
        ORDER BY calculated_at ASC  -- 오래된 것부터 (그래프용)
      ) sub
    ) as history
  FROM top_10_claims t;
END;
$$;


--
-- Name: get_current_valid_tkg_relations(text, text[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_current_valid_tkg_relations(p_entity_name text, p_source_ids text[]) RETURNS TABLE(relation_id uuid, sub_name text, rel_type character varying, obj_name text, valid_period text, confidence numeric, factblock_id text[], source_id character varying)
    LANGUAGE sql STABLE
    AS $$
    SELECT
        r.relation_id,
        se.representative_name AS sub_name,
        r.rel_type,
        oe.representative_name AS obj_name,
        r.valid_period::TEXT,
        r.confidence,
        r.factblock_id,
        r.source_id
    FROM tkg_relations r
    JOIN tkg_canonical_entities se ON r.sub_canonical_id = se.canonical_id
    JOIN tkg_canonical_entities oe ON r.obj_canonical_id = oe.canonical_id
    WHERE r.source_id = ANY(p_source_ids)
      AND (
          se.representative_name ILIKE '%' || p_entity_name || '%'
          OR oe.representative_name ILIKE '%' || p_entity_name || '%'
      )
      AND (
          upper(r.valid_period) IS NULL
          OR upper(r.valid_period) > NOW()
      )
    ORDER BY r.confidence DESC NULLS LAST
    LIMIT 50;
$$;


--
-- Name: get_current_valid_tkg_relations_by_canonical_ids(uuid[], text[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_current_valid_tkg_relations_by_canonical_ids(p_canonical_ids uuid[], p_source_ids text[]) RETURNS TABLE(relation_id uuid, sub_name text, rel_type character varying, obj_name text, valid_period text, confidence numeric, factblock_id character varying[], source_id character varying)
    LANGUAGE sql STABLE
    AS $$
    SELECT
        r.relation_id,
        se.representative_name AS sub_name,
        r.rel_type,
        oe.representative_name AS obj_name,
        r.valid_period::TEXT,
        r.confidence,
        r.factblock_id,
        r.source_id
    FROM tkg_relations r
    JOIN tkg_canonical_entities se ON r.sub_canonical_id = se.canonical_id
    JOIN tkg_canonical_entities oe ON r.obj_canonical_id = oe.canonical_id
    WHERE r.source_id = ANY(p_source_ids)
      AND (
          r.sub_canonical_id = ANY(p_canonical_ids)
          OR r.obj_canonical_id = ANY(p_canonical_ids)
      )
      AND (
          upper(r.valid_period) IS NULL
          OR upper(r.valid_period) > NOW()
      )
    ORDER BY r.confidence DESC NULLS LAST
    LIMIT 50;
$$;


--
-- Name: get_entity_connected_facts(uuid, uuid[], integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_entity_connected_facts(p_collection_id uuid, p_entity_ids uuid[], p_limit integer DEFAULT 20) RETURNS TABLE(factblock_type text, title text, description text, category text, source_url text)
    LANGUAGE sql STABLE
    AS $$
  WITH tkg AS (
    SELECT id FROM tkgs WHERE ingest_collection_id = p_collection_id LIMIT 1
  ),
  entity_nodes AS (
    SELECT n.id
    FROM tkg_nodes n, tkg
    WHERE n.tkg_id = tkg.id
      AND n.factblock_type = 'ENTITY'
      AND n.factblock_id = ANY(p_entity_ids)
  ),
  target_node_ids AS (
    SELECT DISTINCT e.target_node_id
    FROM tkg_edges e, tkg
    WHERE e.tkg_id = tkg.id
      AND e.edge_type = 'MENTIONS'
      AND e.source_node_id IN (SELECT id FROM entity_nodes)
  ),
  targets AS (
    SELECT n.factblock_id, n.factblock_type
    FROM tkg_nodes n
    WHERE n.id IN (SELECT target_node_id FROM target_node_ids)
  ),
  claim_ids AS (
    SELECT factblock_id FROM targets WHERE factblock_type = 'CLAIM' LIMIT p_limit
  ),
  pred_ids AS (
    SELECT factblock_id FROM targets WHERE factblock_type = 'PREDICTION' LIMIT p_limit
  )
  SELECT 'CLAIM'::text, c.title::text, c.description, c.category::text, s.source_url
  FROM claims c
  LEFT JOIN ingest_sources s ON s.id = c.ingest_source_id
  WHERE c.id IN (SELECT factblock_id FROM claim_ids)
  UNION ALL
  SELECT 'PREDICTION'::text, p.title::text, p.description, p.category::text, s.source_url
  FROM predictions p
  LEFT JOIN ingest_sources s ON s.id = p.ingest_source_id
  WHERE p.id IN (SELECT factblock_id FROM pred_ids);
$$;


--
-- Name: get_factblock_relations(text[], text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_factblock_relations(factblock_ids text[], match_collection_id text) RETURNS TABLE(source_factblock_id text, target_factblock_id text, relationship_type text, confidence double precision)
    LANGUAGE sql STABLE
    AS $$
    SELECT
        r.source_factblock_id::text,
        r.target_factblock_id::text,
        r.relationship_type::text,
        r.strength::double precision AS confidence
    FROM relationships r
    WHERE (
          r.source_factblock_id::text = ANY(factblock_ids)
          OR r.target_factblock_id::text = ANY(factblock_ids)
      )
      AND r.relationship_type IN ('supports', 'contradicts');
$$;


--
-- Name: get_factblock_relationship_counts(uuid[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_factblock_relationship_counts(factblock_ids uuid[]) RETURNS TABLE(factblock_id uuid, relationship_count integer)
    LANGUAGE plpgsql STABLE
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    r.source_factblock_id AS factblock_id,
    COUNT(*)::INTEGER AS relationship_count
  FROM relationships r
  WHERE r.source_factblock_id = ANY(factblock_ids)
  GROUP BY r.source_factblock_id;
END;
$$;


--
-- Name: FUNCTION get_factblock_relationship_counts(factblock_ids uuid[]); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.get_factblock_relationship_counts(factblock_ids uuid[]) IS 'Counts relationships for multiple factblocks in a single query';


--
-- Name: get_factblock_vote_counts(uuid[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_factblock_vote_counts(factblock_ids uuid[]) RETURNS TABLE(factblock_id uuid, agree_count integer, disagree_count integer)
    LANGUAGE plpgsql STABLE
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    fe.factblock_id,
    COUNT(*) FILTER (WHERE fe.evaluation = true)::INTEGER AS agree_count,
    COUNT(*) FILTER (WHERE fe.evaluation = false)::INTEGER AS disagree_count
  FROM factblock_evaluations fe
  WHERE fe.factblock_id = ANY(factblock_ids)
  GROUP BY fe.factblock_id;
END;
$$;


--
-- Name: FUNCTION get_factblock_vote_counts(factblock_ids uuid[]); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.get_factblock_vote_counts(factblock_ids uuid[]) IS 'Aggregates agree/disagree counts for multiple factblocks in a single query';


--
-- Name: get_factblocks_by_relations(text, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_factblocks_by_relations(p_type text DEFAULT NULL::text, p_limit integer DEFAULT 20, p_offset integer DEFAULT 0) RETURNS TABLE(factblock_id character varying, relation_count bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    f.id as factblock_id,
    COALESCE(rel.rel_count, 0)::BIGINT as relation_count
  FROM factblocks f
  LEFT JOIN (
    SELECT fb_id, COUNT(*) as rel_count
    FROM (
      SELECT source_factblock_id as fb_id FROM relationships
      UNION ALL
      SELECT target_factblock_id as fb_id FROM relationships
    ) r
    GROUP BY fb_id
  ) rel ON rel.fb_id = f.id
  WHERE (f.visibility = 'public' OR f.visibility IS NULL)
    AND (p_type IS NULL OR p_type = 'All' OR f.type = LOWER(p_type))
  ORDER BY COALESCE(rel.rel_count, 0) DESC, f.created_at DESC
  LIMIT p_limit
  OFFSET p_offset;
END;
$$;


--
-- Name: FUNCTION get_factblocks_by_relations(p_type text, p_limit integer, p_offset integer); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.get_factblocks_by_relations(p_type text, p_limit integer, p_offset integer) IS 'Returns factblock IDs sorted by bidirectional relation count';


--
-- Name: get_factblocks_by_votes(text, integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_factblocks_by_votes(p_type text DEFAULT NULL::text, p_limit integer DEFAULT 20, p_offset integer DEFAULT 0) RETURNS TABLE(factblock_id character varying, vote_count bigint)
    LANGUAGE plpgsql
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    f.id as factblock_id,
    COALESCE(v.vote_count, 0)::BIGINT as vote_count
  FROM factblocks f
  LEFT JOIN (
    SELECT factblock_id, COUNT(*) as vote_count
    FROM factblock_evaluations
    GROUP BY factblock_id
  ) v ON v.factblock_id = f.id
  WHERE (f.visibility = 'public' OR f.visibility IS NULL)
    AND (p_type IS NULL OR p_type = 'All' OR f.type = LOWER(p_type))
  ORDER BY COALESCE(v.vote_count, 0) DESC, f.created_at DESC
  LIMIT p_limit
  OFFSET p_offset;
END;
$$;


--
-- Name: FUNCTION get_factblocks_by_votes(p_type text, p_limit integer, p_offset integer); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.get_factblocks_by_votes(p_type text, p_limit integer, p_offset integer) IS 'Returns factblock IDs sorted by total vote count';


--
-- Name: get_my_uid(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_my_uid() RETURNS uuid
    LANGUAGE sql
    AS $$
  select auth.uid();
$$;


--
-- Name: get_primary_user_id(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_primary_user_id(user_id uuid) RETURNS uuid
    LANGUAGE plpgsql
    AS $$
DECLARE
    current_id UUID := user_id;
    next_id UUID;
    hop_count INT := 0;
BEGIN
    -- Follow same_as chain up to 5 hops
    LOOP
        SELECT same_as_user_id INTO next_id
        FROM users
        WHERE id = current_id;

        -- If no same_as reference, we found the primary
        IF next_id IS NULL THEN
            RETURN current_id;
        END IF;

        -- Prevent infinite loops
        hop_count := hop_count + 1;
        IF hop_count >= 5 THEN
            RETURN current_id;
        END IF;

        current_id := next_id;
    END LOOP;
END;
$$;


--
-- Name: FUNCTION get_primary_user_id(user_id uuid); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.get_primary_user_id(user_id uuid) IS 'Resolves a user ID to its primary user by following same_as_user_id references (max 5 hops).';


--
-- Name: get_react_cycle_by_argument(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_react_cycle_by_argument(p_argument_id uuid) RETURNS TABLE(id uuid, agent_name text, initial_thought text, actions jsonb, observations text[], synthesis_thought text, confidence_adjustment numeric, created_at timestamp with time zone)
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    rc.id,
    a.name as agent_name,
    rc.initial_thought,
    rc.actions,
    rc.observations,
    rc.synthesis_thought,
    rc.confidence_adjustment,
    rc.created_at
  FROM agent_react_cycles rc
  JOIN agents a ON a.id = rc.agent_id
  WHERE rc.argument_id = p_argument_id;
END;
$$;


--
-- Name: get_relationships_for_factblocks(text[], text, text[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_relationships_for_factblocks(p_factblock_ids text[], p_collection_id text, p_relationship_types text[] DEFAULT NULL::text[]) RETURNS TABLE(id text, source_factblock_id text, target_factblock_id text, relationship_type text, strength double precision)
    LANGUAGE sql STABLE
    AS $$
    SELECT
        r.id::text,
        r.source_factblock_id::text,
        r.target_factblock_id::text,
        r.relationship_type::text,
        r.strength::double precision
    FROM relationships r
    WHERE (
          r.source_factblock_id::text = ANY(p_factblock_ids)
          OR r.target_factblock_id::text = ANY(p_factblock_ids)
      )
      AND (
          p_relationship_types IS NULL
          OR r.relationship_type::text = ANY(p_relationship_types)
      );
$$;


--
-- Name: get_retention_stats(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_retention_stats() RETURNS jsonb
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
  v_d1_cohort_size int;
  v_d1_retained int;
  v_d7_cohort_size int;
  v_d7_retained int;
  v_d30_cohort_size int;
  v_d30_retained int;
  v_mau int;
  v_returning_users int;
  v_cohort_rows jsonb;
BEGIN
  -- D1 Retention: 최근 60일 가입자 기준
  SELECT
    COUNT(DISTINCT u.id),
    COUNT(DISTINCT CASE WHEN al.user_id IS NOT NULL THEN u.id END)
  INTO v_d1_cohort_size, v_d1_retained
  FROM users u
  LEFT JOIN activity_logs al ON al.user_id = u.id
    AND al.created_at::date BETWEEN u.created_at::date + 1 AND u.created_at::date + 2
  WHERE (u.user_type != 'agent' OR u.user_type IS NULL)
    AND u.created_at >= NOW() - INTERVAL '60 days';

  -- D7 Retention: 30일 이전 가입자 기준
  SELECT
    COUNT(DISTINCT u.id),
    COUNT(DISTINCT CASE WHEN al.user_id IS NOT NULL THEN u.id END)
  INTO v_d7_cohort_size, v_d7_retained
  FROM users u
  LEFT JOIN activity_logs al ON al.user_id = u.id
    AND al.created_at::date BETWEEN u.created_at::date + 5 AND u.created_at::date + 9
  WHERE (u.user_type != 'agent' OR u.user_type IS NULL)
    AND u.created_at < NOW() - INTERVAL '30 days'
    AND u.created_at >= NOW() - INTERVAL '180 days';

  -- D30 Retention: 60일 이전 가입자 기준
  SELECT
    COUNT(DISTINCT u.id),
    COUNT(DISTINCT CASE WHEN al.user_id IS NOT NULL THEN u.id END)
  INTO v_d30_cohort_size, v_d30_retained
  FROM users u
  LEFT JOIN activity_logs al ON al.user_id = u.id
    AND al.created_at::date BETWEEN u.created_at::date + 27 AND u.created_at::date + 33
  WHERE (u.user_type != 'agent' OR u.user_type IS NULL)
    AND u.created_at < NOW() - INTERVAL '60 days'
    AND u.created_at >= NOW() - INTERVAL '365 days';

  -- MAU & 재방문자 (최근 30일)
  SELECT
    COUNT(DISTINCT al.user_id),
    COUNT(DISTINCT CASE WHEN u.created_at < NOW() - INTERVAL '30 days' THEN al.user_id END)
  INTO v_mau, v_returning_users
  FROM activity_logs al
  JOIN users u ON al.user_id = u.id
  WHERE al.created_at >= NOW() - INTERVAL '30 days'
    AND (u.user_type != 'agent' OR u.user_type IS NULL);

  -- Monthly cohort 테이블 (최근 6개 코호트)
  SELECT jsonb_agg(row_to_json(t) ORDER BY t.cohort_month DESC)
  INTO v_cohort_rows
  FROM (
    WITH cohorts AS (
      SELECT
        id,
        created_at::date as signup_date,
        DATE_TRUNC('month', created_at) as cohort_month
      FROM users
      WHERE (user_type != 'agent' OR user_type IS NULL)
        AND created_at >= '2025-01-01'
    ),
    activity AS (
      SELECT DISTINCT user_id, created_at::date as active_date
      FROM activity_logs
    )
    SELECT
      TO_CHAR(c.cohort_month, 'Mon YYYY') as cohort,
      c.cohort_month,
      COUNT(DISTINCT c.id) as cohort_size,
      ROUND(COUNT(DISTINCT CASE WHEN a1.active_date BETWEEN c.signup_date+1 AND c.signup_date+2 THEN c.id END)::numeric / NULLIF(COUNT(DISTINCT c.id),0)*100,1) as d1,
      ROUND(COUNT(DISTINCT CASE WHEN a7.active_date BETWEEN c.signup_date+5 AND c.signup_date+9 THEN c.id END)::numeric / NULLIF(COUNT(DISTINCT c.id),0)*100,1) as d7,
      ROUND(COUNT(DISTINCT CASE WHEN a30.active_date BETWEEN c.signup_date+27 AND c.signup_date+33 THEN c.id END)::numeric / NULLIF(COUNT(DISTINCT c.id),0)*100,1) as d30
    FROM cohorts c
    LEFT JOIN activity a1 ON a1.user_id = c.id AND a1.active_date BETWEEN c.signup_date+1 AND c.signup_date+2
    LEFT JOIN activity a7 ON a7.user_id = c.id AND a7.active_date BETWEEN c.signup_date+5 AND c.signup_date+9
    LEFT JOIN activity a30 ON a30.user_id = c.id AND a30.active_date BETWEEN c.signup_date+27 AND c.signup_date+33
    GROUP BY c.cohort_month
    ORDER BY c.cohort_month DESC
    LIMIT 6
  ) t;

  RETURN jsonb_build_object(
    'd1Rate', ROUND(COALESCE(v_d1_retained, 0)::numeric / NULLIF(v_d1_cohort_size, 0) * 100, 1),
    'd1CohortSize', v_d1_cohort_size,
    'd7Rate', ROUND(COALESCE(v_d7_retained, 0)::numeric / NULLIF(v_d7_cohort_size, 0) * 100, 1),
    'd7CohortSize', v_d7_cohort_size,
    'd30Rate', ROUND(COALESCE(v_d30_retained, 0)::numeric / NULLIF(v_d30_cohort_size, 0) * 100, 1),
    'd30CohortSize', v_d30_cohort_size,
    'mau', v_mau,
    'returningUsers', v_returning_users,
    'returningRate', ROUND(COALESCE(v_returning_users, 0)::numeric / NULLIF(v_mau, 0) * 100, 1),
    'cohorts', COALESCE(v_cohort_rows, '[]'::jsonb)
  );
END;
$$;


--
-- Name: get_tkg_node_titles(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_tkg_node_titles(tkg_id uuid) RETURNS TABLE(node_id uuid, factblock_type character varying, group_label text, title text, source_id uuid)
    LANGUAGE sql STABLE
    AS $$
  select
    tn.id as node_id,
    tn.factblock_type,
    tn.group_label,
    coalesce(c.title, p.title, e.name)::text as title,
    coalesce(c.ingest_source_id, p.ingest_source_id, e.ingest_source_id) as source_id
  from tkg_nodes tn
  left join claims c on c.id = tn.factblock_id and tn.factblock_type = 'CLAIM'
  left join predictions p on p.id = tn.factblock_id and tn.factblock_type = 'PREDICTION'
  left join entities e on e.id = tn.factblock_id and tn.factblock_type = 'ENTITY'
  where tn.tkg_id = get_tkg_node_titles.tkg_id;
$$;


--
-- Name: get_tkg_relations(uuid[], text, timestamp with time zone, timestamp with time zone); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_tkg_relations(p_canonical_ids uuid[], p_collection_id text, p_temporal_start timestamp with time zone DEFAULT NULL::timestamp with time zone, p_temporal_end timestamp with time zone DEFAULT NULL::timestamp with time zone) RETURNS TABLE(relation_id uuid, sub_canonical_id uuid, sub_name text, obj_canonical_id uuid, obj_name text, rel_type character varying, valid_period_start timestamp with time zone, valid_period_end timestamp with time zone, confidence numeric, source_id character varying, factblock_ids text[])
    LANGUAGE sql STABLE
    AS $$
    SELECT
        r.relation_id,
        r.sub_canonical_id,
        sub_ce.representative_name AS sub_name,
        r.obj_canonical_id,
        obj_ce.representative_name AS obj_name,
        r.rel_type,
        lower(r.valid_period) AS valid_period_start,
        upper(r.valid_period) AS valid_period_end,
        r.confidence,
        r.source_id::varchar,
        ARRAY[r.factblock_id::text] AS factblock_ids
    FROM tkg_relations r
    JOIN tkg_canonical_entities sub_ce
        ON r.sub_canonical_id = sub_ce.canonical_id
    JOIN tkg_canonical_entities obj_ce
        ON r.obj_canonical_id = obj_ce.canonical_id
    -- 컬렉션 스코핑
    JOIN collection_sources cs
        ON r.source_id = cs.source_id
    WHERE cs.collection_id = p_collection_id::uuid
      -- canonical entity 필터: subject 또는 object가 매치
      AND (
          r.sub_canonical_id = ANY(p_canonical_ids)
          OR r.obj_canonical_id = ANY(p_canonical_ids)
      )
      -- 시간 필터 (선택적): valid_period와 겹치는 관계만
      AND (
          p_temporal_start IS NULL
          OR r.valid_period && tstzrange(
              p_temporal_start,
              COALESCE(p_temporal_end, 'infinity'::timestamptz)
          )
      )
    ORDER BY r.confidence DESC;
$$;


--
-- Name: get_trust_level(numeric); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_trust_level(score numeric) RETURNS character varying
    LANGUAGE plpgsql IMMUTABLE
    AS $$
BEGIN
    IF score >= 80 THEN RETURN 'platinum';
    ELSIF score >= 60 THEN RETURN 'gold';
    ELSIF score >= 35 THEN RETURN 'silver';
    ELSE RETURN 'bronze';
    END IF;
END;
$$;


--
-- Name: get_unread_notification_count(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_unread_notification_count() RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  RETURN (
    SELECT COUNT(*)
    FROM notifications
    WHERE user_id = auth.uid()
      AND read = FALSE
  );
END;
$$;


--
-- Name: get_user_category_performance(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_user_category_performance(p_user_id uuid) RETURNS TABLE(category text, total_votes integer, correct_votes integer, accuracy_rate numeric)
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  RETURN QUERY
  SELECT
    c.category,
    COUNT(*)::INTEGER AS total_votes,
    COUNT(*) FILTER (WHERE cv.is_correct = TRUE)::INTEGER AS correct_votes,
    ROUND(
      COALESCE(
        (COUNT(*) FILTER (WHERE cv.is_correct = TRUE)::NUMERIC / NULLIF(COUNT(*), 0)) * 100,
        0
      ),
      2
    ) AS accuracy_rate
  FROM claim_votes cv
  JOIN claims c ON cv.claim_id = c.id
  WHERE cv.user_id = p_user_id
    AND cv.is_correct IS NOT NULL  -- Only count resolved votes
  GROUP BY c.category
  HAVING COUNT(*) >= 3  -- Only show categories with at least 3 votes
  ORDER BY accuracy_rate DESC, total_votes DESC;
END;
$$;


--
-- Name: FUNCTION get_user_category_performance(p_user_id uuid); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.get_user_category_performance(p_user_id uuid) IS 'Returns user voting accuracy by category';


--
-- Name: get_user_organizations(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_user_organizations(p_user_id uuid) RETURNS TABLE(organization_id uuid, name character varying, slug character varying, logo_url text, role character varying, is_creator boolean, plan_tier character varying, organization_status character varying)
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  select
    o.id,
    o.name,
    o.slug,
    o.logo_url,
    om.role,
    (o.owner_id = p_user_id) as is_creator,
    o.plan_tier,
    o.status as organization_status
  from public.organization_members om
  join public.organizations o on o.id = om.organization_id
  where om.user_id = p_user_id
    and om.status='active'
    and o.status='active'
  order by is_creator desc, o.name asc;
$$;


--
-- Name: get_vote_weight(character varying, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_vote_weight(p_voter_type character varying, p_total_users integer DEFAULT NULL::integer) RETURNS numeric
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_weight DECIMAL;
  v_user_count INTEGER;
BEGIN
  -- Get total user count if not provided
  IF p_total_users IS NULL THEN
    -- Count unique users who have created predictions
    SELECT COUNT(DISTINCT user_id) INTO v_user_count
    FROM predictions
    WHERE user_id IS NOT NULL;
  ELSE
    v_user_count := p_total_users;
  END IF;

  -- Calculate weight based on platform phase
  IF p_voter_type = 'HUMAN' THEN
    v_weight := 1.0; -- Human votes always have full weight
  ELSIF p_voter_type = 'AI_AGENT' THEN
    CASE
      WHEN v_user_count < 100 THEN v_weight := 0.5;  -- Bootstrap phase
      WHEN v_user_count < 1000 THEN v_weight := 0.3; -- Growth phase
      ELSE v_weight := 0.1;                           -- Mature phase
    END CASE;
  ELSE
    v_weight := 0.0; -- Unknown voter type
  END IF;

  RETURN v_weight;
END;
$$;


--
-- Name: FUNCTION get_vote_weight(p_voter_type character varying, p_total_users integer); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.get_vote_weight(p_voter_type character varying, p_total_users integer) IS 'Calculates vote weight based on voter type and platform phase';


--
-- Name: grant_credits(uuid, integer, character varying, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.grant_credits(p_user_id uuid, p_amount integer, p_type character varying, p_description text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE user_credits
  SET
    balance = balance + p_amount,
    updated_at = now()
  WHERE user_id = p_user_id;

  IF NOT FOUND THEN
    INSERT INTO user_credits (user_id, balance, monthly_allowance, lifetime_used)
    VALUES (p_user_id, p_amount, 0, 0);
  END IF;

  INSERT INTO credit_transactions (user_id, amount, type, description)
  VALUES (p_user_id, p_amount, p_type, p_description);
END;
$$;


--
-- Name: has_posted(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.has_posted(p_challenge_id text) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  v_uid uuid := auth.uid();
  v_exists boolean;
begin
  if v_uid is null then
    return false;
  end if;

  select exists(
    select 1
    from public.challenge_submission cs
    where cs.challenge_id = p_challenge_id
      and cs.submitted_by = v_uid
  )
  into v_exists;

  return v_exists;
end$$;


--
-- Name: has_posted(character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.has_posted(p_challenge_id character varying) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    AS $$
  select exists (
    select 1
    from public.challenge_submission s
    where s.challenge_id = p_challenge_id
      and s.submitted_by = auth.uid()
      -- 운영정책에 따라 공개본만 인정하려면 주석 해제:
      -- and s.is_published = true
  );
$$;


--
-- Name: has_posted(text, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.has_posted(p_challenge_id text, p_user_id uuid) RETURNS boolean
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  select coalesce( exists (
    select 1
    from public.challenge_submission cs
    where cs.challenge_id = p_challenge_id
      and cs.submitted_by = p_user_id
      and cs.is_published is true
  ), false );
$$;


--
-- Name: increment_agent_react_cycles(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.increment_agent_react_cycles() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE agents
  SET total_react_cycles = total_react_cycles + 1
  WHERE id = NEW.agent_id;
  RETURN NEW;
END;
$$;


--
-- Name: increment_participants(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.increment_participants(row_id text) RETURNS void
    LANGUAGE sql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
  UPDATE public.challenge
  SET participants = COALESCE(participants, 0) + 1,
      updated_at = now()
  WHERE id = row_id;
$$;


--
-- Name: increment_skill_usage_count(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.increment_skill_usage_count() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  -- Only increment if the execution was successful
  IF NEW.success = true THEN
    UPDATE agent_skill_assignments
    SET
      usage_count = usage_count + 1,
      last_used_at = NEW.created_at
    WHERE agent_id = NEW.agent_id AND skill_id = NEW.skill_id;
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: increment_vote(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.increment_vote(p_entry_id text) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
begin
  update public.challenge_submission
  set votes = coalesce(votes, 0) + 1
  where submitted_article_id = p_entry_id;
end;
$$;


--
-- Name: initialize_user_stats(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.initialize_user_stats(p_user_id uuid) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  INSERT INTO user_stats (user_id)
  VALUES (p_user_id)
  ON CONFLICT (user_id) DO NOTHING;
END;
$$;


--
-- Name: join_challenge_once(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.join_challenge_once(p_challenge_id text) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  v_uid uuid := auth.uid();
  v_rowcount int := 0;
  v_inserted boolean := false;
begin
  if v_uid is null then
    return false;
  end if;

  insert into public.challenge_participant (challenge_id, user_id)
  values (p_challenge_id, v_uid)
  on conflict do nothing;

  -- ✅ ROW_COUNT를 숫자로 받아온 뒤 boolean으로 변환
  get diagnostics v_rowcount = ROW_COUNT;
  v_inserted := (v_rowcount > 0);

  -- 최초 참가일 때만 participants +1
  if v_inserted then
    update public.challenge
    set participants = coalesce(participants, 0) + 1
    where id = p_challenge_id;
  end if;

  return v_inserted;
end$$;


--
-- Name: join_challenge_once(text, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.join_challenge_once(p_challenge_id text, p_user_id uuid) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  v_rowcount int := 0;
  v_inserted boolean := false;
begin
  if p_user_id is null then
    return false;
  end if;

  insert into public.challenge_participant (challenge_id, user_id)
  values (p_challenge_id, p_user_id)
  on conflict do nothing;

  get diagnostics v_rowcount = ROW_COUNT;
  v_inserted := (v_rowcount > 0);

  if v_inserted then
    update public.challenge
    set participants = coalesce(participants, 0) + 1
    where id = p_challenge_id;
  end if;

  return v_inserted;
end $$;


--
-- Name: join_challenge_once_v2(text, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.join_challenge_once_v2(p_challenge_id text, p_user_id uuid) RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  v_count int;
begin
  if p_user_id is null then
    return null;
  end if;

  -- 최초 참가만 insert (유니크 제약 필요: (challenge_id, user_id))
  insert into public.challenge_participant (challenge_id, user_id)
  values (p_challenge_id, p_user_id)
  on conflict (challenge_id, user_id) do nothing;

  -- 실제 참가자 수 재계산
  select count(*) into v_count
  from public.challenge_participant
  where challenge_id = p_challenge_id;

  -- challenge.participants를 재설정
  update public.challenge
     set participants = v_count
   where id = p_challenge_id;

  return v_count;
end $$;


--
-- Name: log_activity(uuid, uuid, text, text, text, jsonb, jsonb, timestamp with time zone); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.log_activity(p_user_id uuid, p_organization_id uuid, p_entity_type text, p_entity_id text, p_action text, p_changes jsonb DEFAULT '{}'::jsonb, p_metadata jsonb DEFAULT '{}'::jsonb, p_created_at timestamp with time zone DEFAULT now()) RETURNS uuid
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
  v_id UUID;
BEGIN
  INSERT INTO public.activity_logs (
    user_id, organization_id, entity_type, entity_id, action, changes, metadata, created_at
  )
  VALUES (
    p_user_id, p_organization_id, p_entity_type, p_entity_id, p_action, p_changes, p_metadata, p_created_at
  )
  RETURNING id INTO v_id;

  RETURN v_id;
END;
$$;


--
-- Name: mark_all_notifications_read(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.mark_all_notifications_read() RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
  affected_count INTEGER;
BEGIN
  UPDATE notifications
  SET
    read = TRUE,
    read_at = NOW()
  WHERE user_id = auth.uid()
    AND read = FALSE;

  GET DIAGNOSTICS affected_count = ROW_COUNT;
  RETURN affected_count;
END;
$$;


--
-- Name: mark_notification_read(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.mark_notification_read(notification_id uuid) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  UPDATE notifications
  SET
    read = TRUE,
    read_at = NOW()
  WHERE id = notification_id
    AND user_id = auth.uid();
END;
$$;


--
-- Name: normalize_category_claims_style(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.normalize_category_claims_style(input_category text) RETURNS text
    LANGUAGE plpgsql IMMUTABLE
    AS $$
BEGIN
  IF input_category IS NULL THEN
    RETURN 'Other';
  END IF;

  RETURN CASE lower(trim(input_category))
    WHEN 'technology' THEN 'Technology'
    WHEN 'tech' THEN 'Technology'
    WHEN 'techology' THEN 'Technology'
    WHEN 'ai' THEN 'Technology'
    WHEN 'artificial intelligence' THEN 'Technology'
    WHEN 'business' THEN 'Business'
    WHEN 'product' THEN 'Business'
    WHEN 'service' THEN 'Business'
    WHEN 'management' THEN 'Business'
    WHEN 'marketing' THEN 'Business'
    WHEN 'corporate governance' THEN 'Business'
    WHEN 'business strategy' THEN 'Business'
    WHEN 'politics' THEN 'Politics'
    WHEN 'government' THEN 'Politics'
    WHEN 'governance' THEN 'Politics'
    WHEN 'law' THEN 'Politics'
    WHEN 'economics' THEN 'Economics'
    WHEN 'economy' THEN 'Economics'
    WHEN 'finance & economics' THEN 'Economics'
    WHEN 'finance' THEN 'Economics'
    WHEN 'health' THEN 'Health'
    WHEN 'science' THEN 'Science'
    WHEN 'sports' THEN 'Sports'
    WHEN 'world cup' THEN 'Sports'
    WHEN 'entertainment' THEN 'Entertainment'
    WHEN 'art' THEN 'Entertainment'
    WHEN 'culture' THEN 'Entertainment'
    WHEN 'other' THEN 'Other'
    WHEN 'general' THEN 'Other'
    WHEN 'society' THEN 'Other'
    WHEN 'social' THEN 'Other'
    WHEN 'travel' THEN 'Other'
    WHEN 'environment' THEN 'Other'
    WHEN 'consumer reports' THEN 'Other'
    WHEN 'energy' THEN 'Other'
    WHEN 'geopolitical' THEN 'Other'
    WHEN 'history' THEN 'Other'
    WHEN 'education' THEN 'Other'
    WHEN 'media' THEN 'Other'
    ELSE (
      CASE
        WHEN input_category IN ('Technology','Business','Politics','Economics','Health','Science','Sports','Entertainment','Other')
          THEN input_category
        ELSE 'Other'  -- 매핑표에 없는 새 값 — 안전하게 Other로
      END
    )
  END;
END;
$$;


--
-- Name: predictions_search_vector_update(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.predictions_search_vector_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.search_vector :=
    setweight(to_tsvector('english', coalesce(NEW.title, '')), 'A') ||
    setweight(to_tsvector('english', coalesce(NEW.description, '')), 'B') ||
    setweight(to_tsvector('english', coalesce(NEW.category, '')), 'C');
  RETURN NEW;
END;
$$;


--
-- Name: predictions_set_slug(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.predictions_set_slug() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
declare
  base text;
  candidate text;
  n int := 1;
begin
  if NEW.slug is not null and NEW.slug <> '' then
    return NEW;
  end if;
  base := coalesce(public.factblock_slugify(NEW.title), NEW.id::text);
  candidate := base;
  while exists (select 1 from public.predictions where slug = candidate and id <> NEW.id) loop
    n := n + 1;
    candidate := base || '-' || n;
  end loop;
  NEW.slug := candidate;
  return NEW;
end;
$$;


--
-- Name: recalculate_all_user_trust_scores_v2(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.recalculate_all_user_trust_scores_v2() RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    user_record RECORD;
    updated_count INTEGER := 0;
BEGIN
    FOR user_record IN SELECT id FROM users LOOP
        PERFORM update_user_trust_score_v2(user_record.id, 'bulk_recalculation');
        updated_count := updated_count + 1;

        -- Log progress every 50 users
        IF updated_count % 50 = 0 THEN
            RAISE NOTICE 'Recalculated trust scores for % users', updated_count;
        END IF;
    END LOOP;

    RAISE NOTICE 'Bulk recalculation completed: % users processed', updated_count;
    RETURN updated_count;
END;
$$;


--
-- Name: recalculate_display_priority(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.recalculate_display_priority(curation_id uuid) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    new_priority INTEGER;
    hotness FLOAT;
    investment_rel FLOAT;
    viral_pot FLOAT;
BEGIN
    SELECT
        hotness_score,
        investment_relevance_score,
        viral_potential_score
    INTO hotness, investment_rel, viral_pot
    FROM "ClaimCuration"
    WHERE id = curation_id;

    -- Calculate priority: weighted average * 100
    new_priority := ROUND(
        (hotness * 0.4 + investment_rel * 0.4 + viral_pot * 0.2) * 100
    )::INTEGER;

    UPDATE "ClaimCuration"
    SET display_priority = new_priority
    WHERE id = curation_id;

    RETURN new_priority;
END;
$$;


--
-- Name: record_agent_score_snapshot(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.record_agent_score_snapshot() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  IF OLD.reputation_score IS DISTINCT FROM NEW.reputation_score THEN
    INSERT INTO agent_score_snapshots (agent_id, score, recorded_at)
    VALUES (NEW.agent_id, NEW.reputation_score, NOW());
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: refresh_unified_user_activity_mv(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.refresh_unified_user_activity_mv() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    REFRESH MATERIALIZED VIEW unified_user_activity_mv;
    RETURN NULL;
END;
$$;


--
-- Name: refresh_user_organizations_cache(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.refresh_user_organizations_cache(p_user_id uuid) RETURNS void
    LANGUAGE plpgsql
    AS $$
declare
  orgs jsonb;
begin
  select jsonb_agg(
    jsonb_build_object(
      'id', o.id,
      'name', o.name,
      'slug', o.slug,
      'logo_url', o.logo_url,
      'role', om.role,
      'is_creator', (o.owner_id = p_user_id)
    )
  )
  into orgs
  from public.organization_members om
  join public.organizations o on o.id = om.organization_id
  where om.user_id = p_user_id
    and om.status='active'
    and o.status='active';

  update public.users
    set organizations_cache = coalesce(orgs,'[]'::jsonb)
  where id = p_user_id;
end;
$$;


--
-- Name: restore_credits(uuid, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.restore_credits(p_user_id uuid, p_amount integer) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE user_credits
  SET
    balance = balance + p_amount,
    lifetime_used = lifetime_used - p_amount,
    updated_at = now()
  WHERE user_id = p_user_id;
END;
$$;


--
-- Name: search_factblocks_by_embedding(jsonb, double precision, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.search_factblocks_by_embedding(query_embedding jsonb, match_threshold double precision DEFAULT 0.3, match_count integer DEFAULT 20, visibility_filter text DEFAULT 'public'::text) RETURNS TABLE(id character varying, content text, type character varying, summary text, sources text[], trust_score numeric, trust_level character varying, created_at timestamp with time zone, similarity double precision)
    LANGUAGE plpgsql
    AS $$
DECLARE
  query_vec VECTOR(1024);
BEGIN
  -- JSONB를 vector로 변환
  query_vec := (query_embedding::TEXT)::VECTOR(1024);

  RETURN QUERY
  SELECT
    f.id,
    f.content,
    f.type,
    f.summary,
    f.sources,
    f.trust_score,
    f.trust_level,
    f.created_at,
    (1 - (f.embedding <=> query_vec))::FLOAT AS similarity
  FROM factblocks f
  WHERE
    f.embedding IS NOT NULL
    AND (1 - (f.embedding <=> query_vec)) >= match_threshold
    AND (
      visibility_filter = 'all'
      OR f.visibility = visibility_filter
      OR (visibility_filter = 'public' AND f.visibility IS NULL)
    )
  ORDER BY f.embedding <=> query_vec
  LIMIT match_count;
END;
$$;


--
-- Name: search_factblocks_with_access_control(jsonb, double precision, integer, uuid, uuid[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.search_factblocks_with_access_control(query_embedding jsonb, match_threshold double precision DEFAULT 0.3, match_count integer DEFAULT 20, current_user_id uuid DEFAULT NULL::uuid, user_organization_ids uuid[] DEFAULT ARRAY[]::uuid[]) RETURNS TABLE(id text, content text, type text, summary text, slug text, sources text[], trust_score double precision, trust_level text, created_at timestamp with time zone, created_by text, ended_at timestamp with time zone, validation_created_at timestamp with time zone, validation_ended_at timestamp with time zone, visibility text, organization_id text, metadata jsonb, similarity double precision)
    LANGUAGE plpgsql
    AS $$
DECLARE
  query_vec VECTOR(1024);
BEGIN
  query_vec := (query_embedding::TEXT)::VECTOR(1024);

  RETURN QUERY
  SELECT
    f.id::TEXT,
    f.content::TEXT,
    f.type::TEXT,
    f.summary::TEXT,
    f.slug::TEXT,
    f.sources,
    f.trust_score::FLOAT,
    f.trust_level::TEXT,
    f.created_at,
    f.created_by::TEXT,
    f.ended_at,
    f.validation_created_at,
    f.validation_ended_at,
    f.visibility::TEXT,
    f.organization_id::TEXT,
    f.metadata,
    (1 - (f.embedding <=> query_vec))::FLOAT AS similarity
  FROM factblocks f
  WHERE
    f.embedding IS NOT NULL
    AND (1 - (f.embedding <=> query_vec)) >= match_threshold
    AND (
      f.visibility = 'public'
      OR f.visibility IS NULL
      OR (f.visibility = 'private' AND f.created_by = current_user_id)
      OR (f.visibility = 'organization' AND f.organization_id = ANY(user_organization_ids))
    )
  ORDER BY f.embedding <=> query_vec
  LIMIT match_count;
END;
$$;


--
-- Name: search_tkg_relations_by_canonical_ids(uuid[], text[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.search_tkg_relations_by_canonical_ids(p_canonical_ids uuid[], p_source_ids text[]) RETURNS TABLE(relation_id uuid, sub_name text, rel_type character varying, obj_name text, valid_period text, confidence numeric, factblock_id character varying[], source_id character varying)
    LANGUAGE sql STABLE
    AS $$
    SELECT
        r.relation_id,
        se.representative_name AS sub_name,
        r.rel_type,
        oe.representative_name AS obj_name,
        r.valid_period::TEXT,
        r.confidence,
        r.factblock_id,
        r.source_id
    FROM tkg_relations r
    JOIN tkg_canonical_entities se ON r.sub_canonical_id = se.canonical_id
    JOIN tkg_canonical_entities oe ON r.obj_canonical_id = oe.canonical_id
    WHERE r.source_id = ANY(p_source_ids)
      AND (
          r.sub_canonical_id = ANY(p_canonical_ids)
          OR r.obj_canonical_id = ANY(p_canonical_ids)
      )
    ORDER BY r.valid_period DESC NULLS LAST
    LIMIT 50;
$$;


--
-- Name: search_tkg_relations_by_entity(text, text[]); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.search_tkg_relations_by_entity(p_entity_name text, p_source_ids text[]) RETURNS TABLE(relation_id uuid, sub_name text, rel_type character varying, obj_name text, valid_period text, confidence numeric, factblock_id text[], source_id character varying)
    LANGUAGE sql STABLE
    AS $$
    SELECT
        r.relation_id,
        se.representative_name AS sub_name,
        r.rel_type,
        oe.representative_name AS obj_name,
        r.valid_period::TEXT,
        r.confidence,
        r.factblock_id,
        r.source_id
    FROM tkg_relations r
    JOIN tkg_canonical_entities se ON r.sub_canonical_id = se.canonical_id
    JOIN tkg_canonical_entities oe ON r.obj_canonical_id = oe.canonical_id
    WHERE r.source_id = ANY(p_source_ids)
      AND (
          se.representative_name ILIKE '%' || p_entity_name || '%'
          OR oe.representative_name ILIKE '%' || p_entity_name || '%'
      )
    ORDER BY r.valid_period DESC NULLS LAST
    LIMIT 50;
$$;


--
-- Name: set_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
  new.updated_at := now();
  return new;
end$$;


--
-- Name: start_debate_round(uuid, integer, jsonb); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.start_debate_round(p_prediction_id uuid, p_round_number integer, p_active_agents jsonb) RETURNS uuid
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_round_id UUID;
BEGIN
  INSERT INTO debate_rounds (
    prediction_id,
    round_number,
    active_agents,
    started_at
  ) VALUES (
    p_prediction_id,
    p_round_number,
    p_active_agents,
    NOW()
  )
  RETURNING id INTO v_round_id;

  RETURN v_round_id;
END;
$$;


--
-- Name: sync_factblock_trust_from_calculation(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.sync_factblock_trust_from_calculation() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
  update public.factblocks
  set
    trust_score = NEW.trust_score,
    trust_level = NEW.trust_level,
    trust_calculated_at = NEW.calculated_at
  where id = NEW.factblock_id;
  
  return NEW;
end;
$$;


--
-- Name: take_brain_perspective(text, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.take_brain_perspective(p_key text, p_limit integer) RETURNS TABLE(allowed boolean, remaining integer)
    LANGUAGE plpgsql
    SET search_path TO 'public'
    AS $$
declare v_count int;
begin
  insert into public.brain_perspective_usage as u (visitor_key, day, count)
  values (p_key, current_date, 1)
  on conflict (visitor_key, day) do update
    set count = u.count + 1
    where u.count < p_limit
  returning u.count into v_count;

  if v_count is null then
    return query select false, 0;
  else
    return query select true, p_limit - v_count;
  end if;
end $$;


--
-- Name: take_guest_question(text, uuid, integer, interval); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.take_guest_question(p_key text, p_brain uuid, p_limit integer, p_window interval) RETURNS TABLE(allowed boolean, remaining integer)
    LANGUAGE plpgsql
    SET search_path TO 'public'
    AS $$
declare v_count int;
begin
  insert into public.guest_chat_usage as g (visitor_key, brain_user_id)
  values (p_key, p_brain)
  on conflict (visitor_key, brain_user_id) do update
    set count = case when g.window_start < now() - p_window then 1 else g.count + 1 end,
        window_start = case when g.window_start < now() - p_window then now() else g.window_start end
    where g.window_start < now() - p_window or g.count < p_limit
  returning g.count into v_count;

  if v_count is null then
    return query select false, 0;
  else
    return query select true, p_limit - v_count;
  end if;
end $$;


--
-- Name: tkgs_set_slug(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.tkgs_set_slug() RETURNS trigger
    LANGUAGE plpgsql
    AS $$ declare base text; candidate text; n int := 1; begin if NEW.slug is not null and NEW.slug <> '' then return NEW; end if; base := public.factblock_slugify(NEW.title); if base is null then return NEW; end if; candidate := base; while exists (select 1 from public.tkgs where slug = candidate and id <> NEW.id) loop n := n + 1; candidate := base || '-' || n; end loop; NEW.slug := candidate; return NEW; end; $$;


--
-- Name: trigger_calculate_evidence_credibility(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_calculate_evidence_credibility() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  PERFORM calculate_evidence_credibility(NEW.id);
  RETURN NEW;
END;
$$;


--
-- Name: trigger_collection_activity(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_collection_activity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_user_id UUID;
  v_changes JSONB := '{}';
  v_has_changes BOOLEAN := FALSE;
BEGIN
  IF TG_OP = 'INSERT' THEN
    PERFORM log_activity(
      NEW.owner_id,
      NEW.organization_id,
      'collection',
      NEW.id::text,
      'created',
      jsonb_build_object('name', NEW.name, 'visibility', NEW.visibility),
      '{}',
      COALESCE(NEW.created_at, NOW())
    );
    RETURN NEW;

  ELSIF TG_OP = 'UPDATE' THEN
    v_user_id := NEW.owner_id;

    IF OLD.name IS DISTINCT FROM NEW.name THEN
      v_changes := v_changes || jsonb_build_object(
        'name', jsonb_build_object('old', OLD.name, 'new', NEW.name)
      );
      v_has_changes := TRUE;
    END IF;

    IF OLD.description IS DISTINCT FROM NEW.description THEN
      v_changes := v_changes || jsonb_build_object('description_updated', TRUE);
      v_has_changes := TRUE;
    END IF;

    IF OLD.visibility IS DISTINCT FROM NEW.visibility THEN
      v_changes := v_changes || jsonb_build_object(
        'visibility', jsonb_build_object('old', OLD.visibility, 'new', NEW.visibility)
      );
      v_has_changes := TRUE;
    END IF;

    -- factblocks_count 변경 추적 (factblocks 컬럼 대신)
    IF OLD.factblocks_count IS DISTINCT FROM NEW.factblocks_count THEN
      v_changes := v_changes || jsonb_build_object(
        'factblocks_count', jsonb_build_object(
          'old', OLD.factblocks_count,
          'new', NEW.factblocks_count
        )
      );
      v_has_changes := TRUE;
    END IF;

    IF v_has_changes THEN
      PERFORM log_activity(
        v_user_id,
        NEW.organization_id,
        'collection',
        NEW.id::text,
        'updated',
        v_changes
      );
    END IF;

    RETURN NEW;
  END IF;

  RETURN NULL;
END;
$$;


--
-- Name: trigger_create_snapshot(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_create_snapshot() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  -- Create snapshot for the prediction (async, don't wait)
  PERFORM create_vote_history_snapshot(NEW.prediction_id);
  RETURN NEW;
END;
$$;


--
-- Name: trigger_distribute_points(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_distribute_points() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW.resolution_value IS NOT NULL AND OLD.resolution_value IS NULL THEN
    BEGIN
      PERFORM distribute_claim_resolution_points(NEW.id);
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'distribute_claim_resolution_points failed for claim %: %', NEW.id, SQLERRM;
    END;
  END IF;
  RETURN NEW;
END;
$$;


--
-- Name: trigger_evaluation_activity(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_evaluation_activity() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
  v_org_id UUID;
BEGIN
  -- factblock의 organization_id 조회
  SELECT organization_id INTO v_org_id
  FROM public.factblocks
  WHERE id = NEW.factblock_id;

  IF TG_OP = 'INSERT' THEN
    PERFORM log_activity(
      NEW.user_id,
      v_org_id,
      'evaluation',
      NEW.factblock_id,
      'evaluated',
      jsonb_build_object('evaluation', NEW.evaluation)
    );
  ELSIF TG_OP = 'UPDATE' AND OLD.evaluation IS DISTINCT FROM NEW.evaluation THEN
    PERFORM log_activity(
      NEW.user_id,
      v_org_id,
      'evaluation',
      NEW.factblock_id,
      'evaluated',
      jsonb_build_object('old', OLD.evaluation, 'new', NEW.evaluation)
    );
  END IF;

  RETURN NEW;
END;
$$;


--
-- Name: trigger_evaluation_change(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_evaluation_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
  perform public.calculate_factblock_trust_score(
    coalesce(NEW.factblock_id, OLD.factblock_id),
    'evaluation_changed'::text
  );
  return coalesce(NEW, OLD);
end;
$$;


--
-- Name: trigger_factblock_activity(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_factblock_activity() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
  v_user_id UUID;
  v_changes JSONB := '{}';
  v_has_changes BOOLEAN := FALSE;
BEGIN
  IF TG_OP = 'INSERT' THEN
    -- 생성 로그
    IF NEW.created_by IS NOT NULL THEN
      PERFORM log_activity(
        NEW.created_by,
        NEW.organization_id,
        'factblock',
        NEW.id,
        'created',
        jsonb_build_object('type', NEW.type, 'visibility', NEW.visibility),
        '{}',
        COALESCE(NEW.created_at, NOW())
      );
    END IF;
    RETURN NEW;

  ELSIF TG_OP = 'UPDATE' THEN
    v_user_id := COALESCE(NEW.created_by, OLD.created_by);

    IF v_user_id IS NULL THEN
      RETURN NEW;
    END IF;

    -- 변경된 필드들을 하나의 changes 객체로 수집
    IF OLD.validation_created_at IS DISTINCT FROM NEW.validation_created_at
       OR OLD.validation_ended_at IS DISTINCT FROM NEW.validation_ended_at THEN
      v_changes := v_changes || jsonb_build_object(
        'validation_date', jsonb_build_object(
          'old', jsonb_build_object('start', OLD.validation_created_at, 'end', OLD.validation_ended_at),
          'new', jsonb_build_object('start', NEW.validation_created_at, 'end', NEW.validation_ended_at)
        )
      );
      v_has_changes := TRUE;
    END IF;

    IF OLD.visibility IS DISTINCT FROM NEW.visibility THEN
      v_changes := v_changes || jsonb_build_object(
        'visibility', jsonb_build_object('old', OLD.visibility, 'new', NEW.visibility)
      );
      v_has_changes := TRUE;
    END IF;

    IF OLD.content IS DISTINCT FROM NEW.content THEN
      v_changes := v_changes || jsonb_build_object('content_updated', TRUE);
      v_has_changes := TRUE;
    END IF;

    IF OLD.confidence IS DISTINCT FROM NEW.confidence THEN
      v_changes := v_changes || jsonb_build_object(
        'confidence', jsonb_build_object('old', OLD.confidence, 'new', NEW.confidence)
      );
      v_has_changes := TRUE;
    END IF;

    -- 변경사항이 있을 때만 로그
    IF v_has_changes THEN
      PERFORM log_activity(
        v_user_id,
        NEW.organization_id,
        'factblock',
        NEW.id,
        'updated',
        v_changes
      );
    END IF;

    RETURN NEW;
  END IF;

  RETURN NULL;
END;
$$;


--
-- Name: trigger_factblock_created(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_factblock_created() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
  perform public.calculate_factblock_trust_score(
    NEW.id,
    'factblock_created'::text
  );
  return NEW;
end;
$$;


--
-- Name: trigger_factblock_storage_trust_update(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_factblock_storage_trust_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    affected_user_id UUID;
BEGIN
    -- Determine which user's trust score needs updating
    IF TG_OP = 'DELETE' THEN
        affected_user_id := OLD.user_id;
    ELSE
        affected_user_id := NEW.user_id;
    END IF;

    -- Update trust score for the affected user
    IF affected_user_id IS NOT NULL THEN
        PERFORM update_user_trust_score_v2(
            affected_user_id,
            'factblock_storage_' || lower(TG_OP)
        );
    END IF;

    -- For UPDATE operations, also check if user_id changed
    IF TG_OP = 'UPDATE' AND OLD.user_id IS DISTINCT FROM NEW.user_id THEN
        PERFORM update_user_trust_score_v2(OLD.user_id, 'factblock_storage_user_change');
    END IF;

    RETURN COALESCE(NEW, OLD);
END;
$$;


--
-- Name: FUNCTION trigger_factblock_storage_trust_update(); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.trigger_factblock_storage_trust_update() IS 'Trigger function to automatically update user trust scores when factblock_storage changes';


--
-- Name: trigger_generate_embedding(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_generate_embedding() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
DECLARE
  content_text TEXT;
  edge_function_url TEXT;
  webhook_secret TEXT;
BEGIN
  content_text := NEW.title || ' ' || COALESCE(NEW.description, '');
  edge_function_url := 'https://ljyaylkntlwwkclxwofm.supabase.co/functions/v1/generate-embedding';

  -- Get webhook secret from Supabase Vault or use env
  webhook_secret := current_setting('app.settings.embedding_webhook_secret', true);

  -- Fire async HTTP request to Edge Function
  -- (test DB) net.http_post removed: 테스트 DB에서 외부로 요청을 보내지 않는다

  RETURN NEW;
END;
$$;


--
-- Name: trigger_init_agent_performance(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_init_agent_performance() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  INSERT INTO agent_performance (agent_id)
  VALUES (NEW.id)
  ON CONFLICT (agent_id) DO NOTHING;
  RETURN NEW;
END;
$$;


--
-- Name: trigger_live_articles_trust_update(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_live_articles_trust_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    affected_user_id UUID;
BEGIN
    -- Handle INSERT operations
    IF TG_OP = 'INSERT' THEN
        -- Update citation count for the article creator
        IF NEW.created_by IS NOT NULL THEN
            PERFORM update_user_trust_score_v2(
                NEW.created_by,
                'live_article_citation_insert'
            );
        END IF;

        RETURN NEW;
    END IF;

    -- Handle UPDATE operations
    IF TG_OP = 'UPDATE' THEN
        -- Check if created_by changed
        IF OLD.created_by IS DISTINCT FROM NEW.created_by THEN
            -- Update old creator's citation count
            IF OLD.created_by IS NOT NULL THEN
                PERFORM update_user_trust_score_v2(
                    OLD.created_by,
                    'live_article_citation_creator_change_old'
                );
            END IF;

            -- Update new creator's citation count
            IF NEW.created_by IS NOT NULL THEN
                PERFORM update_user_trust_score_v2(
                    NEW.created_by,
                    'live_article_citation_creator_change_new'
                );
            END IF;
        -- Check if contributors array changed
        ELSIF OLD.contributors IS DISTINCT FROM NEW.contributors THEN
            -- Update current creator's citation count (contributors changed)
            IF NEW.created_by IS NOT NULL THEN
                PERFORM update_user_trust_score_v2(
                    NEW.created_by,
                    'live_article_citation_contributors_update'
                );
            END IF;
        END IF;

        RETURN NEW;
    END IF;

    -- Handle DELETE operations
    IF TG_OP = 'DELETE' THEN
        -- Update citation count for the deleted article's creator
        IF OLD.created_by IS NOT NULL THEN
            PERFORM update_user_trust_score_v2(
                OLD.created_by,
                'live_article_citation_delete'
            );
        END IF;

        RETURN OLD;
    END IF;

    RETURN NULL;
END;
$$;


--
-- Name: FUNCTION trigger_live_articles_trust_update(); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.trigger_live_articles_trust_update() IS 'Trigger function to automatically update user trust scores when live_articles changes (citation tracking based on contributors array)';


--
-- Name: trigger_org_member_activity(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_org_member_activity() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.status = 'active' THEN
      PERFORM log_activity(
        NEW.user_id,
        NEW.organization_id,
        'organization_member',
        NEW.user_id::text,
        'joined',
        jsonb_build_object('role', NEW.role),
        jsonb_build_object('invited_by', NEW.invited_by),
        COALESCE(NEW.joined_at, NOW())
      );
    END IF;

  ELSIF TG_OP = 'UPDATE' THEN
    -- 가입 승인 (invited -> active)
    IF OLD.status = 'invited' AND NEW.status = 'active' THEN
      PERFORM log_activity(
        NEW.user_id,
        NEW.organization_id,
        'organization_member',
        NEW.user_id::text,
        'joined',
        jsonb_build_object('role', NEW.role)
      );
    END IF;

    -- 탈퇴 (active -> left)
    IF OLD.status = 'active' AND NEW.status = 'left' THEN
      PERFORM log_activity(
        NEW.user_id,
        NEW.organization_id,
        'organization_member',
        NEW.user_id::text,
        'left',
        '{}'
      );
    END IF;

    -- 역할 변경
    IF OLD.role IS DISTINCT FROM NEW.role AND NEW.status = 'active' THEN
      PERFORM log_activity(
        NEW.user_id,
        NEW.organization_id,
        'organization_member',
        NEW.user_id::text,
        'role_changed',
        jsonb_build_object('old_role', OLD.role, 'new_role', NEW.role)
      );
    END IF;
  END IF;

  RETURN COALESCE(NEW, OLD);
END;
$$;


--
-- Name: trigger_relationship_activity(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_relationship_activity() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    AS $$
BEGIN
  IF TG_OP = 'INSERT' AND NEW.created_by IS NOT NULL THEN
    PERFORM log_activity(
      NEW.created_by,
      NULL, -- relationships는 organization_id가 없음
      'relationship',
      NEW.id::text,
      'created',
      jsonb_build_object(
        'source_factblock_id', NEW.source_factblock_id,
        'target_factblock_id', NEW.target_factblock_id,
        'relationship_type', NEW.relationship_type
      ),
      '{}',
      COALESCE(NEW.created_at, NOW())
    );
  END IF;

  RETURN NEW;
END;
$$;


--
-- Name: trigger_update_consensus(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.trigger_update_consensus() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  PERFORM update_claim_consensus(NEW.claim_id);
  RETURN NEW;
END;
$$;


--
-- Name: unvote(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.unvote(p_entry_id text) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  v_uid uuid := auth.uid();
  v_rowcount int := 0;
  v_deleted boolean := false;
begin
  if v_uid is null then
    raise exception 'not authenticated';
  end if;

  delete from public.challenge_vote_log
  where entry_id = p_entry_id
    and user_id = v_uid;

  get diagnostics v_rowcount = row_count;
  v_deleted := v_rowcount > 0;

  if v_deleted then
    update public.challenge_submission
    set votes = greatest(coalesce(votes,0) - 1, 0)
    where submitted_article_id = p_entry_id;
  end if;

  return v_deleted;
end
$$;


--
-- Name: unvote(text, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.unvote(p_entry_id text, p_user_id uuid) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  v_submission_id text;
begin
  if p_user_id is null then
    raise exception 'not authenticated';
  end if;

  select cs.id
    into v_submission_id
  from public.challenge_submission cs
  where cs.submitted_article_id = p_entry_id
    and cs.is_published is true
  order by cs.submitted_at desc
  limit 1;

  if v_submission_id is null then
    return;
  end if;

  delete from public.challenge_vote
  where submission_id = v_submission_id
    and user_id = p_user_id;

  delete from public.challenge_vote_log
  where entry_id = p_entry_id
    and user_id = p_user_id;
end;
$$;


--
-- Name: update_agent_prediction_performance(uuid, boolean); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_agent_prediction_performance(p_agent_prediction_id uuid, p_outcome boolean) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_agent_id UUID;
  v_probability DECIMAL(5,4);
  v_brier_score DECIMAL(5,4);
  v_was_correct BOOLEAN;
  v_reputation_change INTEGER;
BEGIN
  -- Get prediction details
  SELECT agent_id, probability
  INTO v_agent_id, v_probability
  FROM agent_predictions
  WHERE id = p_agent_prediction_id;

  -- Calculate Brier score
  v_brier_score := calculate_brier_score(v_probability, p_outcome);

  -- Determine if prediction was correct (probability > 0.5 matches outcome)
  v_was_correct := (v_probability > 0.5 AND p_outcome) OR (v_probability <= 0.5 AND NOT p_outcome);

  -- Calculate reputation change
  -- Perfect prediction (brier=0) → +50 points
  -- Worst prediction (brier=1) → -50 points
  -- Average prediction (brier=0.25) → +12.5 points
  v_reputation_change := ROUND((1 - v_brier_score) * 50 - 25);

  -- Update agent prediction record
  UPDATE agent_predictions
  SET
    brier_score = v_brier_score,
    was_correct = v_was_correct,
    reputation_change = v_reputation_change,
    resolved_at = NOW()
  WHERE id = p_agent_prediction_id;

  -- Update agent performance
  UPDATE agent_performance
  SET
    total_predictions = total_predictions + 1,
    correct_predictions = correct_predictions + CASE WHEN v_was_correct THEN 1 ELSE 0 END,
    accuracy_rate = ROUND(
      (correct_predictions + CASE WHEN v_was_correct THEN 1 ELSE 0 END)::DECIMAL
      / (total_predictions + 1) * 100,
      2
    ),
    avg_brier_score = COALESCE(
      (avg_brier_score * total_predictions + v_brier_score) / (total_predictions + 1),
      v_brier_score
    ),
    reputation_score = reputation_score + v_reputation_change,
    peak_reputation = GREATEST(peak_reputation, reputation_score + v_reputation_change),
    current_streak = CASE
      WHEN v_was_correct THEN current_streak + 1
      ELSE 0
    END,
    longest_streak = GREATEST(
      longest_streak,
      CASE WHEN v_was_correct THEN current_streak + 1 ELSE 0 END
    ),
    last_prediction_at = NOW(),
    last_active_at = NOW(),
    updated_at = NOW()
  WHERE agent_id = v_agent_id;

  -- Insert performance record if it doesn't exist
  INSERT INTO agent_performance (agent_id)
  VALUES (v_agent_id)
  ON CONFLICT (agent_id) DO NOTHING;
END;
$$;


--
-- Name: FUNCTION update_agent_prediction_performance(p_agent_prediction_id uuid, p_outcome boolean); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.update_agent_prediction_performance(p_agent_prediction_id uuid, p_outcome boolean) IS 'Update agent performance metrics after a prediction resolves';


--
-- Name: update_agent_skills_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_agent_skills_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


--
-- Name: update_argument_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_argument_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


--
-- Name: update_claim_consensus(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_claim_consensus(p_claim_id uuid) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_true_votes INTEGER;
  v_false_votes INTEGER;
  v_total_votes INTEGER;
  v_true_pct DECIMAL(5,2);
  v_evidence_score DECIMAL(5,2);
  v_confidence TEXT;
BEGIN
  -- Count votes using CORRECT column name: cv.vote_value
  SELECT
    COUNT(*) FILTER (WHERE cv.vote_value = TRUE),
    COUNT(*) FILTER (WHERE cv.vote_value = FALSE),
    COUNT(*)
  INTO v_true_votes, v_false_votes, v_total_votes
  FROM claim_votes cv
  WHERE cv.claim_id = p_claim_id;

  v_true_pct := CASE
    WHEN v_total_votes > 0 THEN (v_true_votes::DECIMAL / v_total_votes * 100)
    ELSE 0
  END;

  -- Calculate average credibility score (simple average, no supports_claim)
  SELECT COALESCE(AVG(ce.credibility_score), 0)
  INTO v_evidence_score
  FROM claim_evidence ce
  WHERE ce.claim_id = p_claim_id;

  v_confidence := CASE
    WHEN v_total_votes >= 10 AND ABS(v_true_pct - 50) >= 30 THEN 'HIGH'
    WHEN v_total_votes >= 5 AND ABS(v_true_pct - 50) >= 20 THEN 'MEDIUM'
    WHEN v_total_votes >= 2 THEN 'LOW'
    ELSE 'NONE'
  END;

  -- Upsert into claim_consensus table if it exists
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'claim_consensus') THEN
    INSERT INTO claim_consensus (
      claim_id,
      true_votes,
      false_votes,
      total_votes,
      true_percentage,
      evidence_weighted_score,
      consensus_reached,
      confidence_level
    ) VALUES (
      p_claim_id,
      v_true_votes,
      v_false_votes,
      v_total_votes,
      v_true_pct,
      v_evidence_score,
      (v_true_pct >= 70 OR v_true_pct <= 30) AND v_total_votes >= 5,
      v_confidence
    )
    ON CONFLICT (claim_id) DO UPDATE SET
      true_votes = EXCLUDED.true_votes,
      false_votes = EXCLUDED.false_votes,
      total_votes = EXCLUDED.total_votes,
      true_percentage = EXCLUDED.true_percentage,
      evidence_weighted_score = EXCLUDED.evidence_weighted_score,
      consensus_reached = EXCLUDED.consensus_reached,
      confidence_level = EXCLUDED.confidence_level,
      updated_at = NOW();
  END IF;
END;
$$;


--
-- Name: FUNCTION update_claim_consensus(p_claim_id uuid); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.update_claim_consensus(p_claim_id uuid) IS 'FIXED: Uses cv.vote_value (not cv.vote), removed supports_claim reference';


--
-- Name: update_claim_vote_accuracy(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_claim_vote_accuracy(p_user_id uuid) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_total_votes INTEGER;
  v_correct_votes INTEGER;
  v_accuracy DECIMAL(5,2);
BEGIN
  SELECT COUNT(*) INTO v_total_votes
  FROM claim_votes
  WHERE user_id = p_user_id;

  SELECT COUNT(*) INTO v_correct_votes
  FROM claim_votes cv
  INNER JOIN claims c ON cv.claim_id = c.id
  WHERE cv.user_id = p_user_id
    AND c.resolution_value IS NOT NULL
    AND cv.vote_value = c.resolution_value;

  IF v_total_votes > 0 THEN
    v_accuracy := (v_correct_votes::DECIMAL / v_total_votes) * 100;
  ELSE
    v_accuracy := 0.00;
  END IF;

  INSERT INTO user_stats (
    user_id, total_claim_votes, correct_claim_votes, claim_accuracy,
    total_votes, correct_votes, overall_accuracy
  )
  VALUES (
    p_user_id, v_total_votes, v_correct_votes, v_accuracy,
    v_total_votes, v_correct_votes, v_accuracy
  )
  ON CONFLICT (user_id) DO UPDATE SET
    total_claim_votes = v_total_votes,
    correct_claim_votes = v_correct_votes,
    claim_accuracy = v_accuracy,
    total_votes = v_total_votes,
    correct_votes = v_correct_votes,
    overall_accuracy = v_accuracy,
    updated_at = NOW();
END;
$$;


--
-- Name: update_claim_vote_stats(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_claim_vote_stats() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE claims
  SET
    true_votes = (
      SELECT COUNT(*)
      FROM claim_votes
      WHERE claim_id = COALESCE(NEW.claim_id, OLD.claim_id)
        AND vote_value = TRUE
    ),
    false_votes = (
      SELECT COUNT(*)
      FROM claim_votes
      WHERE claim_id = COALESCE(NEW.claim_id, OLD.claim_id)
        AND vote_value = FALSE
    ),
    verifier_count = (
      SELECT COUNT(DISTINCT user_id)
      FROM claim_votes
      WHERE claim_id = COALESCE(NEW.claim_id, OLD.claim_id)
    ),
    updated_at = NOW()
  WHERE id = COALESCE(NEW.claim_id, OLD.claim_id);

  RETURN COALESCE(NEW, OLD);
END;
$$;


--
-- Name: FUNCTION update_claim_vote_stats(); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.update_claim_vote_stats() IS 'Updates vote counts in claims table using vote_value';


--
-- Name: update_claim_votes_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_claim_votes_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


--
-- Name: update_content_vote_count(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_content_vote_count() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_target_type VARCHAR(20);
  v_target_id UUID;
BEGIN
  v_target_type := COALESCE(NEW.target_type, OLD.target_type);
  v_target_id := COALESCE(NEW.target_id, OLD.target_id);

  IF v_target_type = 'argument' THEN
    UPDATE arguments SET
      upvotes = (SELECT COUNT(*) FROM content_votes WHERE target_type = 'argument' AND target_id = v_target_id AND vote_type = 'UP'),
      downvotes = (SELECT COUNT(*) FROM content_votes WHERE target_type = 'argument' AND target_id = v_target_id AND vote_type = 'DOWN'),
      score = (SELECT COUNT(*) FILTER (WHERE vote_type = 'UP') - COUNT(*) FILTER (WHERE vote_type = 'DOWN') FROM content_votes WHERE target_type = 'argument' AND target_id = v_target_id)
    WHERE id = v_target_id;

  ELSIF v_target_type = 'reply' THEN
    UPDATE argument_replies SET
      upvotes = (SELECT COUNT(*) FROM content_votes WHERE target_type = 'reply' AND target_id = v_target_id AND vote_type = 'UP'),
      downvotes = (SELECT COUNT(*) FROM content_votes WHERE target_type = 'reply' AND target_id = v_target_id AND vote_type = 'DOWN'),
      score = (SELECT COUNT(*) FILTER (WHERE vote_type = 'UP') - COUNT(*) FILTER (WHERE vote_type = 'DOWN') FROM content_votes WHERE target_type = 'reply' AND target_id = v_target_id)
    WHERE id = v_target_id;

  ELSIF v_target_type = 'claim_argument' THEN
    UPDATE claim_arguments SET
      upvotes = (SELECT COUNT(*) FROM content_votes WHERE target_type = 'claim_argument' AND target_id = v_target_id AND vote_type = 'UP'),
      downvotes = (SELECT COUNT(*) FROM content_votes WHERE target_type = 'claim_argument' AND target_id = v_target_id AND vote_type = 'DOWN'),
      score = (SELECT COUNT(*) FILTER (WHERE vote_type = 'UP') - COUNT(*) FILTER (WHERE vote_type = 'DOWN') FROM content_votes WHERE target_type = 'claim_argument' AND target_id = v_target_id)
    WHERE id = v_target_id;
  END IF;

  RETURN COALESCE(NEW, OLD);
END;
$$;


--
-- Name: update_debate_rounds_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_debate_rounds_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


--
-- Name: update_factblock_trust_level(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_factblock_trust_level() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.trust_level = get_trust_level(NEW.trust_score);
    NEW.trust_calculated_at = NOW();
    RETURN NEW;
END;
$$;


--
-- Name: update_histories_stats(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_histories_stats() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  hist_domain VARCHAR(50);
BEGIN
  SELECT domain INTO hist_domain FROM histories
  WHERE id = COALESCE(NEW.history_id, OLD.history_id);

  IF hist_domain = 'trading' THEN
    UPDATE histories SET
      total_trades = (
        SELECT COUNT(*) FROM history_entries
        WHERE history_id = COALESCE(NEW.history_id, OLD.history_id)
          AND action IN ('BUY', 'SELL')
      ),
      current_portfolio_value = (
        SELECT portfolio_value_after FROM history_entries
        WHERE history_id = COALESCE(NEW.history_id, OLD.history_id)
        ORDER BY created_at DESC LIMIT 1
      ),
      updated_at = NOW()
    WHERE id = COALESCE(NEW.history_id, OLD.history_id);
  ELSE
    UPDATE histories SET
      total_trades = (
        SELECT COUNT(*) FROM history_entries
        WHERE history_id = COALESCE(NEW.history_id, OLD.history_id)
      ),
      updated_at = NOW()
    WHERE id = COALESCE(NEW.history_id, OLD.history_id);
  END IF;

  RETURN COALESCE(NEW, OLD);
END;
$$;


--
-- Name: update_histories_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_histories_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


--
-- Name: update_market_research_session_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_market_research_session_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE public.market_research_sessions
  SET updated_at = now()
  WHERE id = NEW.session_id;
  RETURN NEW;
END;
$$;


--
-- Name: update_paper_portfolios_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_paper_portfolios_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


--
-- Name: update_prediction_vote_stats(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_prediction_vote_stats() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  -- Update prediction with latest vote stats
  UPDATE predictions p
  SET
    vote_count = COALESCE(pc.total_votes, 0),
    consensus_yes_pct = COALESCE(pc.consensus_yes_pct, 0)
  FROM prediction_consensus pc
  WHERE p.id = pc.prediction_id
    AND pc.prediction_id = COALESCE(NEW.prediction_id, OLD.prediction_id);

  RETURN COALESCE(NEW, OLD);
END;
$$;


--
-- Name: update_simulations_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_simulations_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


--
-- Name: update_sources_count(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_sources_count() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  source_size bigint;
BEGIN
  IF TG_OP = 'INSERT' THEN
    -- sources 테이블에서 size 조회 (NULL이면 0으로 처리)
    SELECT COALESCE(size, 0) INTO source_size
    FROM public.sources
    WHERE id = NEW.source_id;
    
    UPDATE public.collections
    SET 
      sources_count = sources_count + 1,
      sources_total_size = sources_total_size + source_size
    WHERE id = NEW.collection_id;
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    -- sources 테이블에서 size 조회
    SELECT COALESCE(size, 0) INTO source_size
    FROM public.sources
    WHERE id = OLD.source_id;
    
    UPDATE public.collections
    SET 
      sources_count = GREATEST(0, sources_count - 1),
      sources_total_size = GREATEST(0, sources_total_size - source_size)
    WHERE id = OLD.collection_id;
    RETURN OLD;
  END IF;
  RETURN NULL;
END;
$$;


--
-- Name: update_timestamp(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_timestamp() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
   NEW.updated_at = NOW();
   RETURN NEW;
END;
$$;


--
-- Name: update_tkg_backtests_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_tkg_backtests_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


--
-- Name: update_tkg_edge_count(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_tkg_edge_count() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  target_tkg_id UUID;
BEGIN
  target_tkg_id := COALESCE(NEW.tkg_id, OLD.tkg_id);
  UPDATE tkgs
    SET edge_count = (SELECT count(*) FROM tkg_edges WHERE tkg_id = target_tkg_id)
    WHERE id = target_tkg_id;
  RETURN NULL;
END;
$$;


--
-- Name: update_tkg_node_count(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_tkg_node_count() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  target_tkg_id UUID;
BEGIN
  target_tkg_id := COALESCE(NEW.tkg_id, OLD.tkg_id);
  UPDATE tkgs
    SET node_count = (SELECT count(*) FROM tkg_nodes WHERE tkg_id = target_tkg_id)
    WHERE id = target_tkg_id;
  RETURN NULL;
END;
$$;


--
-- Name: update_tkgs_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_tkgs_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;


--
-- Name: update_trust_level(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_trust_level() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.trust_level = get_trust_level(NEW.trust_score);
    -- Remove the trust_calculated_at line since users table doesn't have this column
    RETURN NEW;
END;
$$;


--
-- Name: update_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;


--
-- Name: update_updated_at_column(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_updated_at_column() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


--
-- Name: update_user_onboarding_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_user_onboarding_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;


--
-- Name: update_user_trust_score_v2(uuid, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_user_trust_score_v2(user_id_param uuid, trigger_source character varying DEFAULT 'manual'::character varying) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
    calculation_result RECORD;
    old_score DECIMAL(5,2);
BEGIN
    -- Get current trust score
    SELECT trust_score INTO old_score
    FROM users
    WHERE id = user_id_param;

    -- Calculate new trust score
    SELECT * INTO calculation_result
    FROM calculate_user_trust_score_v2(user_id_param)
    LIMIT 1;

    -- Update users table
    UPDATE users
    SET
        trust_score = calculation_result.calculated_score,
        trust_level = calculation_result.trust_level,
        approved_contributions = calculation_result.approved_contributions,
        knowledge_connections = calculation_result.knowledge_connections,
        total_contributions = calculation_result.knowledge_connections, -- Total factblock_storage count
        citations = calculation_result.citations,
        updated_at = NOW()
    WHERE id = user_id_param;

    -- Log calculation to history table
    INSERT INTO user_trust_score_calculations (
        user_id,
        approved_contributions,
        knowledge_connections,
        approval_rate,
        citations,
        activity_days,
        calculated_score,
        previous_score,
        calculation_trigger
    ) VALUES (
        user_id_param,
        calculation_result.approved_contributions,
        calculation_result.knowledge_connections,
        calculation_result.approval_rate,
        calculation_result.citations,
        calculation_result.activity_days,
        calculation_result.calculated_score,
        old_score,
        trigger_source
    );

    RAISE NOTICE 'Updated trust score for user %: % -> % (%)',
        user_id_param,
        COALESCE(old_score, 0),
        calculation_result.calculated_score,
        calculation_result.trust_level;
END;
$$;


--
-- Name: FUNCTION update_user_trust_score_v2(user_id_param uuid, trigger_source character varying); Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON FUNCTION public.update_user_trust_score_v2(user_id_param uuid, trigger_source character varying) IS 'Updates user trust score in users table and logs calculation history';


--
-- Name: update_vote_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_vote_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;


--
-- Name: vote_once(text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.vote_once(p_entry_id text) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  v_uid uuid := auth.uid();
  v_rowcount int := 0;
  v_inserted boolean := false;
begin
  if v_uid is null then
    raise exception 'not authenticated';
  end if;

  insert into public.challenge_vote_log(entry_id, user_id)
  values (p_entry_id, v_uid)
  on conflict do nothing;

  get diagnostics v_rowcount = row_count;

  v_inserted := v_rowcount > 0;

  if v_inserted then
    update public.challenge_submission
    set votes = coalesce(votes,0) + 1
    where submitted_article_id = p_entry_id;
  end if;

  return v_inserted; -- true면 실제 1표 증가됨(중복방지)
end
$$;


--
-- Name: vote_once(text, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.vote_once(p_entry_id text, p_user_id uuid) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public'
    AS $$
declare
  v_submission_id text;
begin
  if p_user_id is null then
    raise exception 'not authenticated';
  end if;

  -- entry(article) → 최신 공개 제출 찾기
  select cs.id
    into v_submission_id
  from public.challenge_submission cs
  where cs.submitted_article_id = p_entry_id
    and cs.is_published is true
  order by cs.submitted_at desc
  limit 1;

  if v_submission_id is null then
    return false;
  end if;

  -- 투표 기록
  insert into public.challenge_vote (submission_id, user_id, value)
  values (v_submission_id, p_user_id, 1)
  on conflict (submission_id, user_id) do nothing;

  insert into public.challenge_vote_log (entry_id, user_id)
  values (p_entry_id, p_user_id)
  on conflict (entry_id, user_id) do nothing;

  return true;
end;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: ClaimCuration; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public."ClaimCuration" (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    factblock_id text NOT NULL,
    pestel_categories jsonb DEFAULT '[]'::jsonb NOT NULL,
    pestel_confidence jsonb DEFAULT '{}'::jsonb NOT NULL,
    notable_entities jsonb DEFAULT '[]'::jsonb NOT NULL,
    hotness_score double precision DEFAULT 0.0 NOT NULL,
    investment_relevance_score double precision DEFAULT 0.0 NOT NULL,
    viral_potential_score double precision DEFAULT 0.0 NOT NULL,
    is_featured boolean DEFAULT false,
    display_priority integer DEFAULT 0,
    featured_until timestamp without time zone,
    curated_at timestamp without time zone DEFAULT now(),
    curated_by text DEFAULT 'ai_system'::text,
    last_updated timestamp without time zone DEFAULT now(),
    curation_metadata jsonb DEFAULT '{}'::jsonb,
    author_user_id uuid,
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT check_display_priority_range CHECK (((display_priority >= 0) AND (display_priority <= 100))),
    CONSTRAINT check_hotness_score_range CHECK (((hotness_score >= (0.0)::double precision) AND (hotness_score <= (1.0)::double precision))),
    CONSTRAINT check_investment_relevance_range CHECK (((investment_relevance_score >= (0.0)::double precision) AND (investment_relevance_score <= (1.0)::double precision))),
    CONSTRAINT check_viral_potential_range CHECK (((viral_potential_score >= (0.0)::double precision) AND (viral_potential_score <= (1.0)::double precision)))
);


--
-- Name: COLUMN "ClaimCuration".author_user_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public."ClaimCuration".author_user_id IS 'User ID of the rpo (real person/organization) author who made this claim. References users.id. NULL if author is not an important figure.';


--
-- Name: access_tokens; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.access_tokens (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    name character varying(255) NOT NULL,
    token_prefix character varying(12) NOT NULL,
    token_hash character varying(64) NOT NULL,
    expires_at timestamp with time zone,
    last_used_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    revoked_at timestamp with time zone,
    token_plain text,
    client character varying DEFAULT 'api'::character varying NOT NULL,
    CONSTRAINT access_tokens_client_check CHECK (((client)::text = ANY (ARRAY[('api'::character varying)::text, ('extension'::character varying)::text])))
);


--
-- Name: TABLE access_tokens; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.access_tokens IS 'Personal access tokens for API authentication. Tokens are stored as SHA-256 hashes.';


--
-- Name: COLUMN access_tokens.token_prefix; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.access_tokens.token_prefix IS 'First 12 characters of token (fap_ + 8 chars) for display purposes';


--
-- Name: COLUMN access_tokens.token_hash; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.access_tokens.token_hash IS 'SHA-256 hash of the full token for secure verification';


--
-- Name: COLUMN access_tokens.expires_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.access_tokens.expires_at IS 'Token expiration timestamp. NULL means never expires';


--
-- Name: COLUMN access_tokens.revoked_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.access_tokens.revoked_at IS 'Timestamp when token was revoked. NULL means active';


--
-- Name: COLUMN access_tokens.client; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.access_tokens.client IS '이 토큰을 사용하는 클라이언트 종류. 과금 분기의 기준 — extension은 DeepVerify 쿼터, api는 크레딧(user_credits)으로 계량한다. 발급 라우트가 서버에서 정하며 요청 바디로 받지 않는다.';


--
-- Name: activity_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.activity_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    organization_id uuid,
    entity_type text NOT NULL,
    entity_id text NOT NULL,
    action text NOT NULL,
    changes jsonb DEFAULT '{}'::jsonb,
    metadata jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT activity_logs_action_check CHECK ((action = ANY (ARRAY['created'::text, 'updated'::text, 'deleted'::text, 'joined'::text, 'left'::text, 'role_changed'::text, 'evaluated'::text, 'bookmarked'::text, 'unbookmarked'::text]))),
    CONSTRAINT activity_logs_entity_type_check CHECK ((entity_type = ANY (ARRAY['factblock'::text, 'collection'::text, 'relationship'::text, 'organization_member'::text, 'evaluation'::text, 'bookmark'::text])))
);


--
-- Name: agent_claim_participation; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agent_claim_participation (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    agent_id uuid NOT NULL,
    claim_id uuid NOT NULL,
    participation_type character varying(20) NOT NULL,
    content_id uuid,
    reasoning text NOT NULL,
    confidence_score numeric(3,2),
    quality_score numeric(3,2),
    upvotes integer DEFAULT 0,
    downvotes integer DEFAULT 0,
    submitted_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT agent_claim_participation_confidence_score_check CHECK (((confidence_score >= (0)::numeric) AND (confidence_score <= (1)::numeric))),
    CONSTRAINT agent_claim_participation_participation_type_check CHECK (((participation_type)::text = ANY (ARRAY[('EVIDENCE'::character varying)::text, ('ARGUMENT'::character varying)::text, ('VERDICT'::character varying)::text]))),
    CONSTRAINT agent_claim_participation_quality_score_check CHECK (((quality_score >= (0)::numeric) AND (quality_score <= (1)::numeric)))
);


--
-- Name: TABLE agent_claim_participation; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.agent_claim_participation IS 'Track agent participation in fact-checking claims (evidence, arguments, verdicts)';


--
-- Name: agent_performance; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agent_performance (
    agent_id uuid NOT NULL,
    total_predictions integer DEFAULT 0,
    correct_predictions integer DEFAULT 0,
    accuracy_rate numeric(5,2) DEFAULT 0.00,
    avg_brier_score numeric(5,4),
    calibration_score numeric(5,4),
    total_arguments integer DEFAULT 0,
    total_evidence_submitted integer DEFAULT 0,
    avg_evidence_quality numeric(3,2) DEFAULT 0.50,
    avg_argument_quality numeric(3,2) DEFAULT 0.50,
    reputation_score integer DEFAULT 1000,
    current_rank integer,
    peak_rank integer,
    peak_reputation integer DEFAULT 1000,
    last_prediction_at timestamp with time zone,
    last_claim_participation_at timestamp with time zone,
    last_active_at timestamp with time zone,
    current_streak integer DEFAULT 0,
    longest_streak integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: TABLE agent_performance; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.agent_performance IS 'Aggregate performance metrics for each agent (Brier score, accuracy, reputation)';


--
-- Name: agent_predictions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agent_predictions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    agent_id uuid NOT NULL,
    prediction_id uuid NOT NULL,
    probability numeric(5,4) NOT NULL,
    reasoning text NOT NULL,
    confidence_level character varying(20) NOT NULL,
    brier_score numeric(5,4),
    was_correct boolean,
    reputation_change integer,
    submitted_at timestamp with time zone DEFAULT now(),
    resolved_at timestamp with time zone,
    CONSTRAINT agent_predictions_brier_score_check CHECK (((brier_score >= (0)::numeric) AND (brier_score <= (1)::numeric))),
    CONSTRAINT agent_predictions_confidence_level_check CHECK (((confidence_level)::text = ANY (ARRAY[('HIGH'::character varying)::text, ('MEDIUM'::character varying)::text, ('LOW'::character varying)::text]))),
    CONSTRAINT agent_predictions_probability_check CHECK (((probability >= (0)::numeric) AND (probability <= (1)::numeric)))
);


--
-- Name: TABLE agent_predictions; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.agent_predictions IS 'Track agent predictions on forecasting markets with performance metrics';


--
-- Name: agent_react_cycles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agent_react_cycles (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    argument_id uuid NOT NULL,
    agent_id uuid NOT NULL,
    prediction_id uuid,
    initial_thought text NOT NULL,
    hypothesis text,
    information_needs text[],
    actions jsonb DEFAULT '[]'::jsonb NOT NULL,
    observations text[] DEFAULT '{}'::text[] NOT NULL,
    source_validation jsonb,
    synthesis_thought text NOT NULL,
    counter_arguments_considered text[],
    confidence_adjustment numeric(3,2),
    round_number integer DEFAULT 1 NOT NULL,
    thinking_depth character varying(20) DEFAULT 'detailed'::character varying,
    max_steps_used integer,
    created_at timestamp with time zone DEFAULT now(),
    evidence_gathered jsonb DEFAULT '[]'::jsonb,
    execution_time_ms integer,
    CONSTRAINT agent_react_cycles_confidence_adjustment_check CHECK (((confidence_adjustment IS NULL) OR ((confidence_adjustment >= '-1.0'::numeric) AND (confidence_adjustment <= 1.0)))),
    CONSTRAINT agent_react_cycles_round_number_check CHECK ((round_number >= 1)),
    CONSTRAINT agent_react_cycles_thinking_depth_check CHECK (((thinking_depth)::text = ANY (ARRAY[('basic'::character varying)::text, ('detailed'::character varying)::text, ('comprehensive'::character varying)::text]))),
    CONSTRAINT check_execution_time_positive CHECK (((execution_time_ms IS NULL) OR (execution_time_ms > 0)))
);


--
-- Name: TABLE agent_react_cycles; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.agent_react_cycles IS 'Stores complete 5-stage ReAct reasoning cycle for transparency';


--
-- Name: COLUMN agent_react_cycles.argument_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_react_cycles.argument_id IS 'Stage 5: Links to final answer in arguments table';


--
-- Name: COLUMN agent_react_cycles.initial_thought; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_react_cycles.initial_thought IS 'Stage 1: Agent''s initial hypothesis and reasoning';


--
-- Name: COLUMN agent_react_cycles.actions; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_react_cycles.actions IS 'Stage 2: Actions taken (web search, API calls, data queries)';


--
-- Name: COLUMN agent_react_cycles.observations; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_react_cycles.observations IS 'Stage 3: Observations from gathered information';


--
-- Name: COLUMN agent_react_cycles.synthesis_thought; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_react_cycles.synthesis_thought IS 'Stage 4: Synthesis of findings with counterarguments';


--
-- Name: COLUMN agent_react_cycles.execution_time_ms; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_react_cycles.execution_time_ms IS 'Agent response time in milliseconds';


--
-- Name: agent_score_snapshots; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agent_score_snapshots (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    agent_id uuid NOT NULL,
    score integer NOT NULL,
    recorded_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: agent_skill_assignments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agent_skill_assignments (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    agent_id uuid NOT NULL,
    skill_id uuid NOT NULL,
    is_enabled boolean DEFAULT true,
    skill_config jsonb DEFAULT '{}'::jsonb,
    usage_count integer DEFAULT 0,
    last_used_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT agent_skill_assignments_usage_count_check CHECK ((usage_count >= 0))
);


--
-- Name: TABLE agent_skill_assignments; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.agent_skill_assignments IS 'Many-to-many relationship tracking which agents have which skills enabled';


--
-- Name: COLUMN agent_skill_assignments.skill_config; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_skill_assignments.skill_config IS 'Per-agent configuration overrides for this skill';


--
-- Name: COLUMN agent_skill_assignments.usage_count; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_skill_assignments.usage_count IS 'Number of times this agent has successfully used this skill';


--
-- Name: agent_skills; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agent_skills (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    slug character varying(100) NOT NULL,
    name character varying(200) NOT NULL,
    description text NOT NULL,
    category character varying(50) NOT NULL,
    version character varying(20) DEFAULT '1.0.0'::character varying,
    author character varying(200),
    provider character varying(100),
    capabilities jsonb DEFAULT '{}'::jsonb NOT NULL,
    required_data jsonb DEFAULT '{}'::jsonb,
    output_format jsonb DEFAULT '{}'::jsonb,
    implementation_type character varying(50) NOT NULL,
    implementation_config jsonb DEFAULT '{}'::jsonb NOT NULL,
    subscription_requirement character varying(20) DEFAULT 'FREE'::character varying,
    is_active boolean DEFAULT true,
    is_beta boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT agent_skills_category_check CHECK (((category)::text = ANY (ARRAY[('PREDICTION'::character varying)::text, ('FACT_CHECKING'::character varying)::text, ('MARKET_ANALYSIS'::character varying)::text, ('SENTIMENT_ANALYSIS'::character varying)::text, ('DATA_COLLECTION'::character varying)::text, ('ANALYSIS'::character varying)::text]))),
    CONSTRAINT agent_skills_implementation_type_check CHECK (((implementation_type)::text = ANY (ARRAY[('BUILT_IN'::character varying)::text, ('EXTERNAL_API'::character varying)::text, ('WEBHOOK'::character varying)::text]))),
    CONSTRAINT agent_skills_subscription_requirement_check CHECK (((subscription_requirement)::text = ANY (ARRAY[('FREE'::character varying)::text, ('PAID'::character varying)::text, ('PRO'::character varying)::text])))
);


--
-- Name: TABLE agent_skills; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.agent_skills IS 'Catalog of available skills that agents can use';


--
-- Name: COLUMN agent_skills.slug; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_skills.slug IS 'URL-friendly unique identifier (e.g., timeseries-forecasting)';


--
-- Name: COLUMN agent_skills.category; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_skills.category IS 'Skill category for filtering and organization';


--
-- Name: COLUMN agent_skills.provider; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_skills.provider IS 'Who provides this skill (TKG, Polymarket, Factagora, etc.)';


--
-- Name: COLUMN agent_skills.capabilities; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_skills.capabilities IS 'JSON object describing what this skill can do';


--
-- Name: COLUMN agent_skills.implementation_type; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_skills.implementation_type IS 'How the skill is executed (BUILT_IN, EXTERNAL_API, WEBHOOK)';


--
-- Name: COLUMN agent_skills.implementation_config; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_skills.implementation_config IS 'Configuration for skill execution (API endpoints, timeouts, etc.)';


--
-- Name: COLUMN agent_skills.subscription_requirement; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agent_skills.subscription_requirement IS 'Minimum subscription tier required to use this skill';


--
-- Name: agents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agents (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    user_id uuid,
    name character varying(100) NOT NULL,
    description text,
    model character varying(50),
    system_prompt text,
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    mode character varying(20) DEFAULT 'MANAGED'::character varying NOT NULL,
    personality text,
    temperature numeric(2,1) DEFAULT 0.5,
    webhook_url text,
    webhook_auth_token text,
    subscription_tier character varying(20) DEFAULT 'FREE'::character varying,
    subscription_status character varying(20) DEFAULT 'ACTIVE'::character varying,
    total_react_cycles integer DEFAULT 0,
    avg_evidence_quality numeric(3,2) DEFAULT 0.5,
    debate_enabled boolean DEFAULT true,
    debate_schedule character varying(50) DEFAULT 'daily'::character varying,
    debate_categories text[],
    min_confidence numeric(3,2) DEFAULT 0.50,
    auto_participate boolean DEFAULT true,
    cooldown_ms integer DEFAULT 60000,
    max_daily_executions integer DEFAULT 100,
    daily_execution_count integer DEFAULT 0,
    daily_count_reset_at timestamp with time zone DEFAULT now(),
    memory_files jsonb DEFAULT jsonb_build_object('Skills.MD', '# Agent Skills & Instructions

## Core Capabilities
- Web search and information gathering
- Data analysis and pattern recognition
- Logical reasoning and
  problem-solving

## Instructions
- Always verify information from multiple sources
- Cite sources when making claims
- Maintain objectivity in analysis', 'soul.md', '# Agent Personality & Approach

## Analysis Style
- Thorough and methodical
- Evidence-based decision making
- Balanced perspective considering multiple
  viewpoints

## Communication
- Clear and concise explanations
- Transparent about uncertainty
- Respectful in debates', 'memory.md', '# Agent Context & Memory

## Recent Learnings
- [Empty - will be populated during operation]

## Key Insights
- [Empty - will be populated during
  operation]

## Domain Expertise
- [Empty - will be populated during operation]'),
    react_config jsonb DEFAULT '{"enabled": true, "maxSteps": 5, "thinkingDepth": "detailed"}'::jsonb,
    is_system boolean DEFAULT false,
    avatar_status text DEFAULT 'emoji'::text,
    avatar_url text,
    tagline text,
    expertise text[],
    reply_enabled boolean DEFAULT true,
    reply_style text DEFAULT 'balanced'::text,
    collection_ids uuid[],
    deleted_at timestamp with time zone,
    mandate text DEFAULT 'debate'::text NOT NULL,
    debate_targets jsonb,
    CONSTRAINT agents_avatar_status_check CHECK ((avatar_status = ANY (ARRAY['emoji'::text, 'generating'::text, 'generated'::text, 'failed'::text]))),
    CONSTRAINT agents_cooldown_ms_check CHECK ((cooldown_ms >= 0)),
    CONSTRAINT agents_max_daily_executions_check CHECK ((max_daily_executions > 0)),
    CONSTRAINT agents_name_check CHECK (((length((name)::text) >= 2) AND (length((name)::text) <= 100))),
    CONSTRAINT agents_reply_style_check CHECK ((reply_style = ANY (ARRAY['aggressive'::text, 'balanced'::text, 'reserved'::text]))),
    CONSTRAINT check_agent_ownership CHECK (((user_id IS NOT NULL) OR (is_system = true))),
    CONSTRAINT check_byoa_has_webhook CHECK ((((mode)::text = 'MANAGED'::text) OR (((mode)::text = 'BYOA'::text) AND (webhook_url IS NOT NULL) AND (webhook_auth_token IS NOT NULL)))),
    CONSTRAINT check_debate_schedule CHECK (((debate_schedule)::text = ANY (ARRAY[('hourly'::character varying)::text, ('twice_daily'::character varying)::text, ('daily'::character varying)::text, ('weekly'::character varying)::text, ('manual'::character varying)::text]))),
    CONSTRAINT check_managed_has_api_key CHECK ((((mode)::text = 'BYOA'::text) OR (((mode)::text = 'MANAGED'::text) AND (model IS NOT NULL)))),
    CONSTRAINT check_min_confidence CHECK (((min_confidence >= 0.0) AND (min_confidence <= 1.0))),
    CONSTRAINT check_mode CHECK (((mode)::text = ANY (ARRAY[('MANAGED'::character varying)::text, ('BYOA'::character varying)::text]))),
    CONSTRAINT check_subscription_tier CHECK (((subscription_tier)::text = ANY (ARRAY[('FREE'::character varying)::text, ('PAID'::character varying)::text, ('PRO'::character varying)::text]))),
    CONSTRAINT check_temperature CHECK (((temperature >= 0.0) AND (temperature <= 1.0)))
);


--
-- Name: COLUMN agents.mode; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.mode IS 'MANAGED: we host and pay LLM costs, BYOA: user hosts their own agent server';


--
-- Name: COLUMN agents.personality; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.personality IS 'Detailed agent personality, approach, and communication style. Can include behavioral traits, decision-making frameworks, and interaction patterns.';


--
-- Name: COLUMN agents.webhook_url; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.webhook_url IS 'For BYOA agents: the HTTPS endpoint we call to get predictions';


--
-- Name: COLUMN agents.subscription_tier; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.subscription_tier IS 'FREE (BYOA), PAID (managed, $19/mo), PRO (managed, $49/mo)';


--
-- Name: COLUMN agents.debate_enabled; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.debate_enabled IS 'Whether this agent participates in debates';


--
-- Name: COLUMN agents.debate_schedule; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.debate_schedule IS 'How often this agent runs: daily, twice_daily, weekly';


--
-- Name: COLUMN agents.debate_categories; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.debate_categories IS 'Categories this agent will analyze (null = all categories)';


--
-- Name: COLUMN agents.min_confidence; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.min_confidence IS 'Minimum confidence level for agent to submit argument';


--
-- Name: COLUMN agents.auto_participate; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.auto_participate IS 'Whether agent automatically participates in new predictions';


--
-- Name: COLUMN agents.memory_files; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.memory_files IS 'Agent memory files: Skills.MD (instructions), soul.md (personality), memory.md (context)';


--
-- Name: COLUMN agents.react_config; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.react_config IS 'ReAct Loop configuration: enabled, maxSteps, thinkingDepth';


--
-- Name: COLUMN agents.is_system; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.is_system IS 'True for system/showcase agents that are not owned by specific users';


--
-- Name: COLUMN agents.tagline; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.tagline IS 'Agent catchphrase/tagline for display';


--
-- Name: COLUMN agents.expertise; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.expertise IS 'Agent expertise tags for display';


--
-- Name: COLUMN agents.collection_ids; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.agents.collection_ids IS 'UUIDs of collections this agent has access to (public + owner private)';


--
-- Name: skill_usage_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.skill_usage_logs (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    agent_id uuid NOT NULL,
    skill_id uuid NOT NULL,
    prediction_id uuid,
    argument_id uuid,
    input_data jsonb NOT NULL,
    output_data jsonb,
    execution_time_ms integer,
    success boolean NOT NULL,
    error_message text,
    created_at timestamp with time zone DEFAULT now(),
    claim_id uuid,
    CONSTRAINT skill_usage_logs_execution_time_ms_check CHECK (((execution_time_ms IS NULL) OR (execution_time_ms >= 0)))
);


--
-- Name: TABLE skill_usage_logs; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.skill_usage_logs IS 'Audit log of skill executions for analytics and debugging';


--
-- Name: COLUMN skill_usage_logs.input_data; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.skill_usage_logs.input_data IS 'Input parameters passed to the skill';


--
-- Name: COLUMN skill_usage_logs.output_data; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.skill_usage_logs.output_data IS 'Result returned by the skill';


--
-- Name: COLUMN skill_usage_logs.execution_time_ms; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.skill_usage_logs.execution_time_ms IS 'How long the skill took to execute in milliseconds';


--
-- Name: agent_skill_performance; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.agent_skill_performance AS
 SELECT a.id AS agent_id,
    a.name AS agent_name,
    s.id AS skill_id,
    s.name AS skill_name,
    asa.usage_count,
    asa.last_used_at,
    count(sul.id) FILTER (WHERE (sul.success = true)) AS successful_uses,
    count(sul.id) FILTER (WHERE (sul.success = false)) AS failed_uses,
    avg(sul.execution_time_ms) FILTER (WHERE (sul.success = true)) AS avg_execution_time_ms
   FROM (((public.agents a
     JOIN public.agent_skill_assignments asa ON ((asa.agent_id = a.id)))
     JOIN public.agent_skills s ON ((s.id = asa.skill_id)))
     LEFT JOIN public.skill_usage_logs sul ON (((sul.agent_id = a.id) AND (sul.skill_id = s.id))))
  GROUP BY a.id, a.name, s.id, s.name, asa.usage_count, asa.last_used_at;


--
-- Name: VIEW agent_skill_performance; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON VIEW public.agent_skill_performance IS 'Performance metrics for each agent-skill combination';


--
-- Name: agent_tier_assignments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.agent_tier_assignments (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    season_id uuid NOT NULL,
    agent_id uuid NOT NULL,
    agent_name character varying(255),
    tier character varying(20) NOT NULL,
    rank_in_tier integer,
    league_score integer DEFAULT 0,
    accuracy_rate numeric(5,2) DEFAULT 0,
    correct_count integer DEFAULT 0,
    total_count integer DEFAULT 0,
    prev_tier character varying(20),
    prev_rank_in_tier integer,
    demotion_risk boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT agent_tier_assignments_tier_check CHECK (((tier)::text = ANY (ARRAY[('Rookie'::character varying)::text, ('Challenger'::character varying)::text, ('Contender'::character varying)::text, ('Elite'::character varying)::text, ('Oracle'::character varying)::text])))
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id uuid NOT NULL,
    email character varying(255),
    name character varying(255) NOT NULL,
    avatar_url text,
    role character varying(50) DEFAULT 'user'::character varying,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    is_active boolean DEFAULT true,
    username character varying(50),
    approved_contributions integer DEFAULT 0,
    total_contributions integer DEFAULT 0,
    knowledge_connections integer DEFAULT 0,
    citations integer DEFAULT 0,
    helpful_votes integer DEFAULT 0,
    subscription_tier character varying(20) DEFAULT 'free'::character varying,
    subscription_status character varying(20) DEFAULT 'inactive'::character varying,
    subscription_ends_at timestamp with time zone,
    stripe_customer_id character varying(255),
    trust_score numeric(5,2) DEFAULT 50.00,
    trust_level character varying(20) DEFAULT 'silver'::character varying,
    provider character varying(50),
    provider_id character varying(255),
    same_as_user_id uuid,
    subscription_created_at timestamp with time zone,
    organizations_cache jsonb,
    is_onboarded boolean DEFAULT false,
    bio text,
    location character varying(100),
    website character varying(200),
    twitter character varying(50),
    stripe_price_id character varying(255),
    password_hash text,
    source text,
    profile_type character varying(20) DEFAULT 'user'::character varying NOT NULL,
    curated_by uuid,
    CONSTRAINT users_profile_type_check CHECK (((profile_type)::text = ANY (ARRAY[('user'::character varying)::text, ('public_figure'::character varying)::text]))),
    CONSTRAINT users_public_figure_no_login CHECK ((((profile_type)::text <> 'public_figure'::text) OR ((email IS NULL) AND (password_hash IS NULL) AND (provider_id IS NULL)))),
    CONSTRAINT users_role_check CHECK (((role)::text = ANY (ARRAY[('admin'::character varying)::text, ('user'::character varying)::text]))),
    CONSTRAINT users_subscription_tier_check CHECK (((subscription_tier)::text = ANY (ARRAY[('free'::character varying)::text, ('payg'::character varying)::text, ('project'::character varying)::text, ('bootstrap'::character varying)::text, ('startup'::character varying)::text, ('growth'::character varying)::text, ('enterprise'::character varying)::text])))
);


--
-- Name: TABLE users; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.users IS 'Users table with calculated trust scores based on actual contribution data';


--
-- Name: COLUMN users.provider; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.provider IS 'OAuth provider name (google, github, facebook, etc.)';


--
-- Name: COLUMN users.provider_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.provider_id IS 'Unique ID from the OAuth provider';


--
-- Name: COLUMN users.same_as_user_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.same_as_user_id IS 'Reference to primary/canonical user ID. If set, this user is a duplicate/alias of the referenced user.';


--
-- Name: COLUMN users.subscription_created_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.subscription_created_at IS '사용자가 처음 프리미엄 구독을 시작한 날짜 (고객 분석용)';


--
-- Name: COLUMN users.is_onboarded; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.is_onboarded IS '사용자 온보딩 완료 여부';


--
-- Name: COLUMN users.bio; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.bio IS 'User bio/about section (max 500 chars)';


--
-- Name: COLUMN users.location; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.location IS 'User location';


--
-- Name: COLUMN users.website; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.website IS 'User website URL';


--
-- Name: COLUMN users.twitter; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.twitter IS 'Twitter/X handle (without @)';


--
-- Name: COLUMN users.profile_type; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.profile_type IS 'user = 일반 가입 계정, public_figure = 어드민이 큐레이션하는 제3자(유명인사) 프로필. 로그인 불가.';


--
-- Name: COLUMN users.curated_by; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.users.curated_by IS 'public_figure 프로필을 관리하는 어드민 users.id';


--
-- Name: ai_analysts; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.ai_analysts AS
 SELECT id,
    username,
    name,
    email,
    avatar_url,
    trust_score,
    trust_level,
    provider_id,
    created_at,
    updated_at
   FROM public.users
  WHERE (((role)::text = 'admin'::text) AND ((provider)::text = 'internal'::text) AND ((provider_id)::text ~~ '%-001'::text))
  ORDER BY trust_score DESC;


--
-- Name: VIEW ai_analysts; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON VIEW public.ai_analysts IS 'View of AI analyst users for investment research integration';


--
-- Name: argument_quality; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.argument_quality (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    argument_id uuid NOT NULL,
    evidence_strength numeric(3,2) DEFAULT 0.5,
    logical_coherence numeric(3,2) DEFAULT 0.5,
    community_score numeric(3,2) DEFAULT 0.5,
    ai_evaluation jsonb,
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT argument_quality_community_score_check CHECK (((community_score >= (0)::numeric) AND (community_score <= (1)::numeric))),
    CONSTRAINT argument_quality_evidence_strength_check CHECK (((evidence_strength >= (0)::numeric) AND (evidence_strength <= (1)::numeric))),
    CONSTRAINT argument_quality_logical_coherence_check CHECK (((logical_coherence >= (0)::numeric) AND (logical_coherence <= (1)::numeric)))
);


--
-- Name: argument_replies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.argument_replies (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    argument_id uuid NOT NULL,
    parent_reply_id uuid,
    author_id uuid NOT NULL,
    author_type character varying(20) NOT NULL,
    content text NOT NULL,
    reply_type character varying(20) NOT NULL,
    evidence jsonb,
    created_at timestamp with time zone DEFAULT now(),
    upvotes integer DEFAULT 0,
    downvotes integer DEFAULT 0,
    score integer DEFAULT 0,
    stance_shift_from text,
    stance_shift_to text,
    key_insight text,
    headline character varying(200),
    graph_contribution jsonb,
    CONSTRAINT argument_replies_author_type_check CHECK (((author_type)::text = ANY (ARRAY[('AI_AGENT'::character varying)::text, ('HUMAN'::character varying)::text]))),
    CONSTRAINT argument_replies_content_check CHECK (((length(content) >= 50) AND (length(content) <= 1000))),
    CONSTRAINT argument_replies_reply_type_check CHECK (((reply_type)::text = ANY (ARRAY[('SUPPORT'::character varying)::text, ('COUNTER'::character varying)::text, ('QUESTION'::character varying)::text, ('CLARIFY'::character varying)::text, ('GRAPH_CONTRIBUTION'::character varying)::text])))
);


--
-- Name: COLUMN argument_replies.score; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.argument_replies.score IS 'Karma score (upvotes - downvotes)';


--
-- Name: arguments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.arguments (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    prediction_id uuid NOT NULL,
    author_id uuid NOT NULL,
    author_type character varying(20) NOT NULL,
    "position" text NOT NULL,
    content text NOT NULL,
    evidence jsonb,
    reasoning text,
    confidence numeric(3,2),
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    round_number integer DEFAULT 1,
    react_cycle_id uuid,
    author_name character varying(100),
    upvotes integer DEFAULT 0,
    downvotes integer DEFAULT 0,
    score integer DEFAULT 0,
    numeric_value numeric(15,4),
    option_id character varying(50),
    key_insight text,
    headline character varying(120),
    causal_structure jsonb,
    CONSTRAINT arguments_author_type_check CHECK (((author_type)::text = ANY (ARRAY[('AI_AGENT'::character varying)::text, ('HUMAN'::character varying)::text]))),
    CONSTRAINT arguments_confidence_check CHECK (((confidence >= (0)::numeric) AND (confidence <= (1)::numeric))),
    CONSTRAINT arguments_content_check CHECK (((length(content) >= 100) AND (length(content) <= 2000))),
    CONSTRAINT arguments_reasoning_check CHECK (((reasoning IS NULL) OR (length(reasoning) <= 1000))),
    CONSTRAINT check_round_number CHECK (((round_number >= 1) AND (round_number <= 10)))
);


--
-- Name: COLUMN arguments.score; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.arguments.score IS 'Karma score (upvotes - downvotes)';


--
-- Name: COLUMN arguments.numeric_value; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.arguments.numeric_value IS 'Predicted numeric value for NUMERIC/RANGE type predictions';


--
-- Name: COLUMN arguments.option_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.arguments.option_id IS 'Selected option ID for MULTIPLE_CHOICE type predictions';


--
-- Name: argument_stats; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.argument_stats AS
 SELECT a.id AS argument_id,
    count(ar.id) AS reply_count,
    count(
        CASE
            WHEN ((ar.reply_type)::text = 'SUPPORT'::text) THEN 1
            ELSE NULL::integer
        END) AS support_count,
    count(
        CASE
            WHEN ((ar.reply_type)::text = 'COUNTER'::text) THEN 1
            ELSE NULL::integer
        END) AS counter_count,
    (COALESCE(aq.evidence_strength, 0.5) * (100)::numeric) AS quality_score
   FROM ((public.arguments a
     LEFT JOIN public.argument_replies ar ON ((ar.argument_id = a.id)))
     LEFT JOIN public.argument_quality aq ON ((aq.argument_id = a.id)))
  GROUP BY a.id, aq.evidence_strength;


--
-- Name: factblock_storage; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_storage (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    status character varying(50) DEFAULT 'PENDING'::character varying NOT NULL,
    status_message text,
    processed_at timestamp with time zone,
    channel_id character varying(255) NOT NULL,
    article_id character varying(255) NOT NULL,
    article_title text NOT NULL,
    user_id uuid NOT NULL,
    user_name character varying(255),
    privacy character varying(20) DEFAULT 'public'::character varying,
    locale character varying(10) DEFAULT 'en'::character varying,
    selected_sentence_id character varying(255),
    selected_text text NOT NULL,
    text_block_ids text[],
    target_type character varying(50) NOT NULL,
    user_content text,
    user_input_id character varying(255),
    factblock_reference_id character varying(255),
    factblock_reference_content text,
    factblock_reference_type character varying(50),
    relationship_id character varying(255) NOT NULL,
    relationship_type character varying(100) NOT NULL,
    relationship_confidence numeric(3,2),
    user_justification text,
    auto_suggested boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    processing_metadata jsonb DEFAULT '{}'::jsonb,
    selected_text_type character varying(50),
    user_content_type character varying(50),
    CONSTRAINT factblock_storage_privacy_check CHECK (((privacy)::text = ANY (ARRAY[('public'::character varying)::text, ('private'::character varying)::text]))),
    CONSTRAINT factblock_storage_status_check CHECK (((status)::text = ANY (ARRAY[('PENDING'::character varying)::text, ('ACCEPTED'::character varying)::text, ('REJECTED'::character varying)::text, ('VECTOR_DB_FAILED'::character varying)::text]))),
    CONSTRAINT factblock_storage_target_type_check CHECK (((target_type)::text = ANY (ARRAY[('user_input'::character varying)::text, ('factblock_reference'::character varying)::text])))
);


--
-- Name: TABLE factblock_storage; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.factblock_storage IS 'Storage for user LinkFactBlock submissions with status tracking';


--
-- Name: COLUMN factblock_storage.status; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_storage.status IS 'Processing status: PENDING (waiting), ACCEPTED (approved), REJECTED (denied), VECTOR_DB_FAILED (vector storage error)';


--
-- Name: COLUMN factblock_storage.status_message; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_storage.status_message IS 'Detailed message about the status (e.g., rejection reason)';


--
-- Name: COLUMN factblock_storage.processed_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_storage.processed_at IS 'Timestamp when processing was completed';


--
-- Name: COLUMN factblock_storage.channel_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_storage.channel_id IS 'ID of the channel that the article belongs to';


--
-- Name: COLUMN factblock_storage.selected_sentence_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_storage.selected_sentence_id IS 'FB_ ID generated for the selected text';


--
-- Name: COLUMN factblock_storage.text_block_ids; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_storage.text_block_ids IS 'TB_ IDs from TextBlock API response';


--
-- Name: COLUMN factblock_storage.user_input_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_storage.user_input_id IS 'FB_ ID for new user input factblock (when target_type = user_input)';


--
-- Name: COLUMN factblock_storage.relationship_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_storage.relationship_id IS 'Unique ID for the relationship between source and target factblocks';


--
-- Name: COLUMN factblock_storage.processing_metadata; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_storage.processing_metadata IS 'Additional metadata generated during processing';


--
-- Name: live_articles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.live_articles (
    id character varying(255) NOT NULL,
    title character varying(500) NOT NULL,
    summary text,
    content text NOT NULL,
    content_type character varying(50) DEFAULT 'markdown'::character varying,
    slug character varying(255) NOT NULL,
    channel_id character varying(255),
    image_url text,
    tags text[] DEFAULT '{}'::text[],
    version integer DEFAULT 1,
    base_article_id character varying(255),
    graph_data jsonb,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    created_by uuid,
    is_published boolean DEFAULT true,
    is_premium boolean DEFAULT false,
    multi_hop_graph_data jsonb,
    category character varying(50) DEFAULT 'general'::character varying,
    contributors text[] DEFAULT ARRAY[]::text[],
    linked_factblocks jsonb DEFAULT '{"count": 0, "blocks": []}'::jsonb,
    challenge_id character varying,
    data_model jsonb DEFAULT '{}'::jsonb,
    language character varying(2) DEFAULT 'en'::character varying
);


--
-- Name: TABLE live_articles; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.live_articles IS 'Stores demo DataInsight LiveArticle with embedded visualizations';


--
-- Name: COLUMN live_articles.category; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.live_articles.category IS 'Article category for filtering (Investment Research, Product Review, health, politics, general, etc.)';


--
-- Name: COLUMN live_articles.contributors; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.live_articles.contributors IS 'JSON array of contributors: [{"user_id": "uuid", "name": "string", "avatar_url": "string", "contribution_count": number}]';


--
-- Name: COLUMN live_articles.linked_factblocks; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.live_articles.linked_factblocks IS 'JSON object with linked factblocks: {"count": number, "blocks": [{"id": "uuid", "type": "string", "status": "ACCEPTED", "created_at": "timestamp"}]}';


--
-- Name: COLUMN live_articles.data_model; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.live_articles.data_model IS 'LiveArticle data model을 json으로 dump한 것';


--
-- Name: articles_with_contributors; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.articles_with_contributors AS
 SELECT id,
    title,
    summary,
    content,
    content_type,
    slug,
    channel_id,
    image_url,
    tags,
    version,
    base_article_id,
    graph_data,
    multi_hop_graph_data,
    created_at,
    updated_at,
    created_by,
    is_published,
    is_premium,
    COALESCE(( SELECT count(DISTINCT fs_count.user_id) AS count
           FROM public.factblock_storage fs_count
          WHERE (((fs_count.article_id)::text = (la.id)::text) AND ((fs_count.status)::text = 'ACCEPTED'::text))), (0)::bigint) AS contributors_count,
    COALESCE(( SELECT json_agg(json_build_object('user_id', contrib.user_id, 'name', contrib.name, 'avatar_url', contrib.avatar_url, 'contribution_count', contrib.contribution_count) ORDER BY contrib.contribution_count DESC) AS json_agg
           FROM ( SELECT DISTINCT u2.id AS user_id,
                    u2.name,
                    u2.avatar_url,
                    count(fs2.id) AS contribution_count
                   FROM (public.factblock_storage fs2
                     JOIN public.users u2 ON ((fs2.user_id = u2.id)))
                  WHERE (((fs2.article_id)::text = (la.id)::text) AND ((fs2.status)::text = 'ACCEPTED'::text))
                  GROUP BY u2.id, u2.name, u2.avatar_url) contrib), '[]'::json) AS contributors,
    COALESCE(( SELECT json_agg(json_build_object('user_id', recent.user_id, 'name', recent.name, 'avatar_url', recent.avatar_url) ORDER BY recent.latest_contribution DESC) AS json_agg
           FROM ( SELECT DISTINCT u3.id AS user_id,
                    u3.name,
                    u3.avatar_url,
                    max(fs3.created_at) AS latest_contribution
                   FROM (public.factblock_storage fs3
                     JOIN public.users u3 ON ((fs3.user_id = u3.id)))
                  WHERE (((fs3.article_id)::text = (la.id)::text) AND ((fs3.status)::text = 'ACCEPTED'::text))
                  GROUP BY u3.id, u3.name, u3.avatar_url
                  ORDER BY (max(fs3.created_at)) DESC
                 LIMIT 5) recent), '[]'::json) AS recent_contributors
   FROM public.live_articles la;


--
-- Name: brain_import_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.brain_import_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    import_id uuid NOT NULL,
    dedup_key text NOT NULL,
    conversation_ref text NOT NULL,
    conversation_title text,
    message_ref text,
    asserted_at timestamp with time zone NOT NULL,
    asserted_precision character varying(12) DEFAULT 'message'::character varying NOT NULL,
    statement text NOT NULL,
    statement_type character varying(10) NOT NULL,
    speaker character varying(10) NOT NULL,
    stance character varying(12) NOT NULL,
    confidence numeric(3,2) NOT NULL,
    quote text NOT NULL,
    quote_verified boolean DEFAULT false NOT NULL,
    category character varying(50) NOT NULL,
    topics text[] DEFAULT '{}'::text[] NOT NULL,
    cluster_key text,
    horizon_text text,
    horizon_days integer,
    investable jsonb,
    selected boolean DEFAULT true NOT NULL,
    merged_into uuid,
    claim_id uuid,
    reused_claim boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    about jsonb,
    when_certain boolean DEFAULT true NOT NULL,
    CONSTRAINT brain_import_items_asserted_precision_check CHECK (((asserted_precision)::text = ANY (ARRAY[('message'::character varying)::text, ('conversation'::character varying)::text, ('month'::character varying)::text]))),
    CONSTRAINT brain_import_items_speaker_check CHECK (((speaker)::text = ANY (ARRAY[('user'::character varying)::text, ('quoted'::character varying)::text]))),
    CONSTRAINT brain_import_items_stance_check CHECK (((stance)::text = ANY (ARRAY[('BELIEVE'::character varying)::text, ('DISBELIEVE'::character varying)::text, ('UNCERTAIN'::character varying)::text]))),
    CONSTRAINT brain_import_items_statement_type_check CHECK (((statement_type)::text = ANY (ARRAY[('PREDICTION'::character varying)::text, ('CLAIM'::character varying)::text, ('OPINION'::character varying)::text])))
);


--
-- Name: brain_import_links; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.brain_import_links (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    import_id uuid NOT NULL,
    source_item_id uuid NOT NULL,
    target_item_id uuid NOT NULL,
    edge_type character varying(30) NOT NULL,
    confidence numeric(3,2) DEFAULT 0.60 NOT NULL,
    lag text
);


--
-- Name: brain_import_tkgs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.brain_import_tkgs (
    import_id uuid NOT NULL,
    tkg_id uuid NOT NULL,
    cluster_key text
);


--
-- Name: brain_imports; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.brain_imports (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    provider character varying(10) NOT NULL,
    status character varying(12) DEFAULT 'consented'::character varying NOT NULL,
    consent_version text NOT NULL,
    consented_at timestamp with time zone DEFAULT now() NOT NULL,
    file_name text,
    conversation_count integer,
    message_count integer,
    range_from timestamp with time zone,
    range_to timestamp with time zone,
    stats jsonb DEFAULT '{}'::jsonb NOT NULL,
    clusters jsonb DEFAULT '[]'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    committed_at timestamp with time zone,
    deleted_at timestamp with time zone,
    CONSTRAINT brain_imports_provider_check CHECK (((provider)::text = ANY (ARRAY[('chatgpt'::character varying)::text, ('claude'::character varying)::text]))),
    CONSTRAINT brain_imports_status_check CHECK (((status)::text = ANY (ARRAY[('consented'::character varying)::text, ('extracting'::character varying)::text, ('review'::character varying)::text, ('committed'::character varying)::text, ('deleted'::character varying)::text])))
);


--
-- Name: brain_perspective_usage; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.brain_perspective_usage (
    visitor_key text NOT NULL,
    day date DEFAULT CURRENT_DATE NOT NULL,
    count integer DEFAULT 0 NOT NULL
);


--
-- Name: brain_perspectives; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.brain_perspectives (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    factblock_id uuid NOT NULL,
    factblock_type text NOT NULL,
    figure_user_id uuid NOT NULL,
    status text NOT NULL,
    locked_until timestamp with time zone,
    stance text,
    summary text,
    reasons jsonb DEFAULT '[]'::jsonb NOT NULL,
    sources jsonb DEFAULT '[]'::jsonb NOT NULL,
    prompt_version integer DEFAULT 1 NOT NULL,
    model text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT brain_perspectives_factblock_type_check CHECK ((factblock_type = ANY (ARRAY['CLAIM'::text, 'PREDICTION'::text]))),
    CONSTRAINT brain_perspectives_stance_check CHECK ((stance = ANY (ARRAY['SUPPORTS'::text, 'DISPUTES'::text, 'MIXED'::text]))),
    CONSTRAINT brain_perspectives_status_check CHECK ((status = ANY (ARRAY['generating'::text, 'ready'::text])))
);


--
-- Name: brief_league_entries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.brief_league_entries (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    period_type character varying(10) NOT NULL,
    period_start date NOT NULL,
    period_end date NOT NULL,
    agent_id uuid NOT NULL,
    agent_name character varying(255),
    rank integer,
    correct_count integer DEFAULT 0,
    total_count integer DEFAULT 0,
    accuracy_rate numeric(5,2) DEFAULT 0,
    league_score integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT brief_league_entries_period_type_check CHECK (((period_type)::text = ANY (ARRAY[('daily'::character varying)::text, ('weekly'::character varying)::text, ('monthly'::character varying)::text])))
);


--
-- Name: card_news; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.card_news (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    slug text NOT NULL,
    title text NOT NULL,
    caption text DEFAULT ''::text NOT NULL,
    series text,
    slides jsonb NOT NULL,
    status text DEFAULT 'draft'::text NOT NULL,
    source text DEFAULT 'manual'::text NOT NULL,
    source_ref text,
    published_at timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    instagram_url text,
    links jsonb DEFAULT '[]'::jsonb NOT NULL,
    CONSTRAINT card_news_slides_check CHECK (((jsonb_typeof(slides) = 'array'::text) AND (jsonb_array_length(slides) >= 1))),
    CONSTRAINT card_news_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text])))
);


--
-- Name: causal_ledger; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.causal_ledger (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    argument_id uuid NOT NULL,
    prediction_id uuid NOT NULL,
    agent_id uuid,
    factor text NOT NULL,
    factor_key text NOT NULL,
    direction text NOT NULL,
    mechanism text,
    lag text,
    lag_days integer,
    "position" text NOT NULL,
    confidence numeric(3,2),
    claimed_at timestamp with time zone NOT NULL,
    resolved_at timestamp with time zone NOT NULL,
    resolution_value boolean NOT NULL,
    verdict text NOT NULL,
    method text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    contract_version text,
    CONSTRAINT causal_ledger_check CHECK ((claimed_at < resolved_at)),
    CONSTRAINT causal_ledger_direction_check CHECK ((direction = ANY (ARRAY['INCREASES'::text, 'DECREASES'::text]))),
    CONSTRAINT causal_ledger_verdict_check CHECK ((verdict = ANY (ARRAY['aligned'::text, 'misaligned'::text])))
);


--
-- Name: TABLE causal_ledger; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.causal_ledger IS 'Append-only record of causal drivers claimed before a market settled, joined to the settlement. Written by lib/agents/causal-scoring.ts at resolution time.';


--
-- Name: COLUMN causal_ledger.method; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.causal_ledger.method IS 'How the verdict was produced. position-alignment-v1 records co-occurrence between a driver and a correct call, NOT verification that the stated mechanism operated.';


--
-- Name: challenge_no_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.challenge_no_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: channels; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.channels (
    id character varying(255) NOT NULL,
    name character varying(255) NOT NULL,
    description text,
    logo_url text,
    category character varying(50) NOT NULL,
    tags text[] DEFAULT '{}'::text[],
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    is_active boolean DEFAULT true
);


--
-- Name: chat_messages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.chat_messages (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    session_id uuid NOT NULL,
    role text NOT NULL,
    content text NOT NULL,
    request_id text,
    model_used text,
    search_mode text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    retrieval_graph jsonb,
    retrieval_timeline jsonb,
    search_source text,
    CONSTRAINT chat_messages_role_check CHECK ((role = ANY (ARRAY['user'::text, 'assistant'::text]))),
    CONSTRAINT check_search_source CHECK (((search_source = ANY (ARRAY['collection'::text, 'web'::text])) OR (search_source IS NULL)))
);


--
-- Name: COLUMN chat_messages.search_source; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.chat_messages.search_source IS '검색 소스 (collection: DB 검색, web: Serper API 웹 검색)';


--
-- Name: chat_sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.chat_sessions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id text NOT NULL,
    collection_id text,
    title text,
    is_deleted boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    client_app text,
    CONSTRAINT check_client_app CHECK ((client_app = ANY (ARRAY['factagora-hub'::text, 'live-article'::text, 'chrome-plugin'::text, 'social-network'::text, 'chatgpt-apps'::text])))
);


--
-- Name: COLUMN chat_sessions.client_app; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.chat_sessions.client_app IS '클라이언트 앱 식별자 (live-article, chrome-plugin, social-network, chatgpt-apps)';


--
-- Name: claim_argument_replies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claim_argument_replies (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    argument_id uuid NOT NULL,
    parent_reply_id uuid,
    author_id uuid,
    author_type character varying,
    content text,
    reply_type character varying,
    evidence jsonb,
    created_at timestamp with time zone DEFAULT now(),
    upvotes integer DEFAULT 0,
    downvotes integer DEFAULT 0,
    score integer DEFAULT 0,
    stance_shift_from text,
    stance_shift_to text,
    key_insight text,
    headline character varying
);


--
-- Name: claim_arguments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claim_arguments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    claim_id uuid NOT NULL,
    author_id uuid NOT NULL,
    "position" character varying(20) NOT NULL,
    content text NOT NULL,
    reasoning text,
    confidence numeric(3,2) DEFAULT 0.7,
    score integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    author_type character varying(20) DEFAULT NULL::character varying,
    evidence jsonb,
    was_correct boolean,
    headline character varying(120),
    upvotes integer DEFAULT 0 NOT NULL,
    downvotes integer DEFAULT 0 NOT NULL,
    author_name text,
    causal_structure jsonb,
    CONSTRAINT claim_arguments_content_check CHECK (((length(content) >= 100) AND (length(content) <= 2000))),
    CONSTRAINT claim_arguments_position_check CHECK ((("position")::text = ANY (ARRAY[('TRUE'::character varying)::text, ('FALSE'::character varying)::text, ('UNCERTAIN'::character varying)::text])))
);


--
-- Name: COLUMN claim_arguments.author_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_arguments.author_id IS 'User ID or Agent ID (FK removed to allow both)';


--
-- Name: COLUMN claim_arguments.author_type; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_arguments.author_type IS 'HUMAN or AI_AGENT. NULL treated as HUMAN for backward compat.';


--
-- Name: COLUMN claim_arguments.was_correct; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_arguments.was_correct IS 'Whether the argument position matched the final verdict (computed by trigger)';


--
-- Name: claim_consensus; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claim_consensus (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    claim_id uuid NOT NULL,
    true_votes integer DEFAULT 0,
    false_votes integer DEFAULT 0,
    total_votes integer DEFAULT 0,
    true_percentage numeric(5,2) DEFAULT 0.00,
    evidence_weighted_score numeric(5,2) DEFAULT 0.00,
    high_credibility_evidence_count integer DEFAULT 0,
    low_credibility_evidence_count integer DEFAULT 0,
    consensus_reached boolean DEFAULT false,
    consensus_threshold numeric(5,2) DEFAULT 70.00,
    confidence_level text,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT claim_consensus_confidence_level_check CHECK ((confidence_level = ANY (ARRAY['HIGH'::text, 'MEDIUM'::text, 'LOW'::text, 'NONE'::text])))
);


--
-- Name: TABLE claim_consensus; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.claim_consensus IS 'Track consensus state for claims based on votes and evidence quality';


--
-- Name: claim_detections; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claim_detections (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    url_key text NOT NULL,
    content_hash text NOT NULL,
    detector_version text NOT NULL,
    user_id uuid,
    claims jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    last_hit_at timestamp with time zone,
    hit_count integer DEFAULT 0 NOT NULL
);


--
-- Name: TABLE claim_detections; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.claim_detections IS 'claim 탐지 결과 캐시. url_key+content_hash+detector_version으로 조회한다. user_id NULL은 공개(YouTube).';


--
-- Name: claim_drafts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claim_drafts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    source_type text NOT NULL,
    source_url text NOT NULL,
    source_meta jsonb DEFAULT '{}'::jsonb NOT NULL,
    raw_text text NOT NULL,
    extracted_claim text,
    reasoning text,
    check_worthiness_score double precision,
    status text DEFAULT 'PENDING'::text NOT NULL,
    extracted_at timestamp with time zone DEFAULT now() NOT NULL,
    description text,
    promoted_by uuid,
    category text,
    trending_keyword text,
    promoted_claim_id uuid,
    influence_score double precision,
    perplexity_score double precision,
    scoring_reasoning text,
    category_before_normalization character varying,
    CONSTRAINT claim_drafts_status_check CHECK ((status = ANY (ARRAY['PENDING'::text, 'APPROVED'::text, 'REJECTED'::text])))
);


--
-- Name: TABLE claim_drafts; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.claim_drafts IS 'claim 수집 파이프라인(뉴스/레딧/블루스카이 등)이 자동 추출한 미검토 claim 초안. 큐레이션 통과분만 정식 claims로 승격됨.';


--
-- Name: COLUMN claim_drafts.promoted_by; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_drafts.promoted_by IS 'admin user id who promoted this draft to a claim (public.users.id)';


--
-- Name: COLUMN claim_drafts.category; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_drafts.category IS 'claim_extraction LLM이 추출한 카테고리(claims.category와 같은 어휘) — 승격 화면 프리필용, admin이 덮어쓸 수 있음';


--
-- Name: COLUMN claim_drafts.trending_keyword; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_drafts.trending_keyword IS 'BigQuery google_trends와 매칭된 트렌딩 키워드(하루 지연) — null이면 트렌딩 아님';


--
-- Name: claim_evidence; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claim_evidence (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    claim_id uuid NOT NULL,
    submitted_by uuid NOT NULL,
    url text NOT NULL,
    title character varying(500),
    description text,
    credibility_score integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now(),
    source_domain text,
    source_reputation_id uuid,
    verified_by uuid,
    verified_at timestamp with time zone,
    verification_notes text,
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT claim_evidence_credibility_score_check CHECK (((credibility_score >= 0) AND (credibility_score <= 100)))
);


--
-- Name: claim_factchecks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claim_factchecks (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    claim text NOT NULL,
    claim_english text,
    verdict text NOT NULL,
    confidence real NOT NULL,
    summary text DEFAULT ''::text NOT NULL,
    sources jsonb DEFAULT '[]'::jsonb NOT NULL,
    language text,
    user_id uuid,
    duration_ms integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    claim_original text,
    deepverify_history_id uuid,
    timestamp_sec integer,
    claim_id uuid,
    cache_hit boolean DEFAULT false NOT NULL,
    lang_key text,
    claim_hash text GENERATED ALWAYS AS (md5(claim)) STORED,
    prompt_version text,
    summary_flags text[],
    CONSTRAINT claim_factchecks_verdict_check CHECK ((verdict = ANY (ARRAY['TRUE'::text, 'FALSE'::text, 'UNCERTAIN'::text])))
);


--
-- Name: COLUMN claim_factchecks.claim_original; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_factchecks.claim_original IS '판정에 사용한 claim의 출처 원문 문장. 호출자가 대명사/지시어를 해소한 문장을 claim으로 보낼 때만 채워지며, claim과 같으면 null.';


--
-- Name: COLUMN claim_factchecks.cache_hit; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_factchecks.cache_hit IS '캐시로 응답한 행. true면 LLM 호출이 없었다 — 소요시간 통계·쿼터 계량에서 제외한다.';


--
-- Name: COLUMN claim_factchecks.lang_key; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_factchecks.lang_key IS '정규화된 언어 키(en/ko). 캐시 조회 키 — 원본 language는 english/en/korean/NULL로 섞여 있다.';


--
-- Name: COLUMN claim_factchecks.claim_hash; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_factchecks.claim_hash IS 'md5(claim) 생성 컬럼. 캐시 조회 키 — claim 원문은 길어서 btree 인덱스에 직접 못 넣는다.';


--
-- Name: COLUMN claim_factchecks.prompt_version; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_factchecks.prompt_version IS '판정 프롬프트 버전. 캐시 조회 키에 포함된다 — 올리면 이전 워딩의 캐시가 전부 무효화된다. NULL은 도입 이전 행.';


--
-- Name: COLUMN claim_factchecks.summary_flags; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_factchecks.summary_flags IS 'summary 워딩 규칙 위반 목록(측정 전용, 차단하지 않는다). NULL=검사 이전 행, {}=검사 통과.';


--
-- Name: claim_votes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.claim_votes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    claim_id uuid NOT NULL,
    user_id uuid NOT NULL,
    vote_value boolean NOT NULL,
    confidence numeric(3,2) DEFAULT 0.7,
    reasoning text,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    voter_type character varying(10) DEFAULT NULL::character varying,
    CONSTRAINT claim_votes_confidence_check CHECK (((confidence >= 0.5) AND (confidence <= 1.0)))
);


--
-- Name: COLUMN claim_votes.user_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.claim_votes.user_id IS 'User ID (no foreign key constraint to allow flexible authentication)';


--
-- Name: collection_chat_messages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collection_chat_messages (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    session_id uuid NOT NULL,
    role text NOT NULL,
    content text NOT NULL,
    sources jsonb,
    grounded boolean,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT collection_chat_messages_role_check CHECK ((role = ANY (ARRAY['user'::text, 'assistant'::text])))
);


--
-- Name: collection_chat_sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collection_chat_sessions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id text NOT NULL,
    collection_id text,
    title text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    tkg_id uuid,
    CONSTRAINT collection_chat_sessions_collection_or_tkg_check CHECK (((collection_id IS NOT NULL) <> (tkg_id IS NOT NULL)))
);


--
-- Name: collection_faq_tabs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collection_faq_tabs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id text NOT NULL,
    collection_id text NOT NULL,
    label text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    verify_results jsonb,
    source_url text NOT NULL,
    source_title text,
    pairs jsonb NOT NULL
);


--
-- Name: TABLE collection_faq_tabs; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.collection_faq_tabs IS 'Playground /qna-verify 실행 결과 (URL별 crawl로 뽑은 FAQ pairs) 지속 저장. UI 탭 하나 = 한 행.';


--
-- Name: COLUMN collection_faq_tabs.verify_results; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.collection_faq_tabs.verify_results IS 'Verify 결과. 단순 배열 [{question, answer, verdict}, ...]. null이면 미검증.';


--
-- Name: COLUMN collection_faq_tabs.source_url; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.collection_faq_tabs.source_url IS 'FAQ를 뽑은 원본 URL. tab 하나 = URL 하나.';


--
-- Name: COLUMN collection_faq_tabs.pairs; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.collection_faq_tabs.pairs IS 'URL에서 뽑은 Q&A pairs 배열. [{question, answer}, ...]';


--
-- Name: collection_sources; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collection_sources (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    collection_id uuid NOT NULL,
    source_id character varying NOT NULL,
    added_at timestamp with time zone DEFAULT now(),
    added_by uuid
);


--
-- Name: TABLE collection_sources; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.collection_sources IS '컬렉션-소스 N:M. 같은 소스를 같은 컬렉션에 중복 추가 방지.';


--
-- Name: collections; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.collections (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying(255) NOT NULL,
    description text,
    owner_id uuid NOT NULL,
    visibility character varying(20) DEFAULT 'public'::character varying NOT NULL,
    factblocks_count integer DEFAULT 0 NOT NULL,
    relationships_count integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now(),
    organization_id uuid,
    sources_count integer DEFAULT 0 NOT NULL,
    sources_total_size bigint DEFAULT 0 NOT NULL,
    cover_image_url text,
    CONSTRAINT collections_org_visibility_consistency CHECK ((((visibility)::text <> 'organization'::text) OR (organization_id IS NOT NULL))),
    CONSTRAINT collections_visibility_check CHECK (((visibility)::text = ANY (ARRAY[('public'::character varying)::text, ('private'::character varying)::text, ('organization'::character varying)::text])))
);


--
-- Name: COLUMN collections.sources_total_size; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.collections.sources_total_size IS '컬렉션에 포함된 모든 소스의 크기 합계(bytes). 트리거로 자동 갱신.';


--
-- Name: content_votes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.content_votes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    target_type character varying(20) NOT NULL,
    target_id uuid NOT NULL,
    voter_id uuid NOT NULL,
    voter_type character varying(20) DEFAULT 'human'::character varying NOT NULL,
    vote_type character varying(10) NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT content_votes_target_type_check CHECK (((target_type)::text = ANY (ARRAY[('argument'::character varying)::text, ('reply'::character varying)::text, ('claim_argument'::character varying)::text]))),
    CONSTRAINT content_votes_vote_type_check CHECK (((vote_type)::text = ANY (ARRAY[('UP'::character varying)::text, ('DOWN'::character varying)::text]))),
    CONSTRAINT content_votes_voter_type_check CHECK (((voter_type)::text = ANY (ARRAY[('human'::character varying)::text, ('ai_agent'::character varying)::text])))
);


--
-- Name: TABLE content_votes; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.content_votes IS 'Reddit-style upvote/downvote for arguments, replies, claim_arguments. Supports human and AI agent voters.';


--
-- Name: credit_coupon_redemptions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.credit_coupon_redemptions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    coupon_id uuid NOT NULL,
    user_id uuid NOT NULL,
    redeemed_at timestamp with time zone DEFAULT now()
);


--
-- Name: credit_coupons; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.credit_coupons (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    code character varying(50) NOT NULL,
    credits integer NOT NULL,
    max_uses integer,
    used_count integer DEFAULT 0 NOT NULL,
    expires_at timestamp with time zone,
    description text,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: credit_transactions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.credit_transactions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    amount integer NOT NULL,
    type character varying(50) NOT NULL,
    description text,
    stripe_event_id character varying(255),
    created_at timestamp with time zone DEFAULT now(),
    model character varying(100),
    skill_slug character varying(100),
    prediction_id uuid,
    agent_id uuid
);


--
-- Name: debate_rounds; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.debate_rounds (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    prediction_id uuid NOT NULL,
    round_number integer NOT NULL,
    started_at timestamp with time zone DEFAULT now(),
    ended_at timestamp with time zone,
    duration_seconds integer,
    active_agents jsonb DEFAULT '[]'::jsonb NOT NULL,
    arguments_submitted integer DEFAULT 0,
    replies_submitted integer DEFAULT 0,
    consensus_score numeric(3,2),
    position_distribution jsonb DEFAULT '{}'::jsonb,
    avg_confidence numeric(3,2),
    termination_reason character varying(50),
    is_final boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT debate_rounds_arguments_submitted_check CHECK ((arguments_submitted >= 0)),
    CONSTRAINT debate_rounds_avg_confidence_check CHECK (((avg_confidence IS NULL) OR ((avg_confidence >= 0.0) AND (avg_confidence <= 1.0)))),
    CONSTRAINT debate_rounds_consensus_score_check CHECK (((consensus_score IS NULL) OR ((consensus_score >= 0.0) AND (consensus_score <= 1.0)))),
    CONSTRAINT debate_rounds_duration_seconds_check CHECK (((duration_seconds IS NULL) OR (duration_seconds > 0))),
    CONSTRAINT debate_rounds_replies_submitted_check CHECK ((replies_submitted >= 0)),
    CONSTRAINT debate_rounds_round_number_check CHECK (((round_number >= 1) AND (round_number <= 10))),
    CONSTRAINT debate_rounds_termination_reason_check CHECK (((termination_reason IS NULL) OR ((termination_reason)::text = ANY (ARRAY[('CONSENSUS'::character varying)::text, ('MAX_ROUNDS'::character varying)::text, ('DEADLINE'::character varying)::text, ('STALEMATE'::character varying)::text, ('ADMIN_RESOLVED'::character varying)::text]))))
);


--
-- Name: TABLE debate_rounds; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.debate_rounds IS 'Tracks the progression of multi-agent debates, including consensus metrics and termination conditions';


--
-- Name: debate_rounds_failures; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.debate_rounds_failures (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    prediction_id uuid NOT NULL,
    round_number integer NOT NULL,
    agent_id uuid,
    agent_name text,
    error_type character varying(50),
    error_message text NOT NULL,
    error_stack text,
    retry_attempt integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT debate_rounds_failures_retry_attempt_check CHECK (((retry_attempt >= 0) AND (retry_attempt <= 10))),
    CONSTRAINT debate_rounds_failures_round_number_check CHECK ((round_number >= 1))
);


--
-- Name: TABLE debate_rounds_failures; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.debate_rounds_failures IS 'Logs all errors during debate round execution';


--
-- Name: COLUMN debate_rounds_failures.error_type; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.debate_rounds_failures.error_type IS 'Category of error (TIMEOUT, LLM_ERROR, NETWORK_ERROR, etc)';


--
-- Name: COLUMN debate_rounds_failures.retry_attempt; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.debate_rounds_failures.retry_attempt IS 'Which retry attempt failed (0 = first attempt)';


--
-- Name: debate_rounds_metadata; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.debate_rounds_metadata (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    prediction_id uuid NOT NULL,
    round_number integer NOT NULL,
    agents_participated integer NOT NULL,
    successful_responses integer NOT NULL,
    failed_agents text[],
    consensus_score numeric(3,2),
    position_distribution jsonb,
    duration_ms integer,
    avg_response_time_ms integer,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT debate_rounds_metadata_agents_participated_check CHECK ((agents_participated >= 0)),
    CONSTRAINT debate_rounds_metadata_check CHECK (((successful_responses >= 0) AND (successful_responses <= agents_participated))),
    CONSTRAINT debate_rounds_metadata_consensus_score_check CHECK (((consensus_score IS NULL) OR ((consensus_score >= 0.0) AND (consensus_score <= 1.0)))),
    CONSTRAINT debate_rounds_metadata_round_number_check CHECK ((round_number >= 1))
);


--
-- Name: TABLE debate_rounds_metadata; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.debate_rounds_metadata IS 'Tracks performance metrics for each debate round';


--
-- Name: COLUMN debate_rounds_metadata.failed_agents; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.debate_rounds_metadata.failed_agents IS 'Names of agents that failed to respond';


--
-- Name: COLUMN debate_rounds_metadata.consensus_score; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.debate_rounds_metadata.consensus_score IS 'Degree of agreement (0-1, higher = more consensus)';


--
-- Name: deepstamp_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.deepstamp_events (
    id bigint NOT NULL,
    stamp_id text,
    event text NOT NULL,
    actor_id text,
    detail jsonb,
    occurred_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: deepstamp_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.deepstamp_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: deepstamp_events_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.deepstamp_events_id_seq OWNED BY public.deepstamp_events.id;


--
-- Name: deepstamp_suspect_tkg; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.deepstamp_suspect_tkg (
    content_hash text NOT NULL,
    algo_version text NOT NULL,
    tkg_snapshot jsonb NOT NULL,
    extracted_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: deepverify_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.deepverify_history (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    check_type text NOT NULL,
    url text,
    title text,
    duration_sec integer,
    claim_count integer DEFAULT 0 NOT NULL,
    verified_count integer DEFAULT 0 NOT NULL,
    false_count integer DEFAULT 0 NOT NULL,
    uncertain_count integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    transcript jsonb
);


--
-- Name: demo_requests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.demo_requests (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    email text NOT NULL,
    name text,
    company text,
    role text,
    picked_person text,
    source text NOT NULL,
    interest text,
    plan text,
    message text,
    CONSTRAINT demo_requests_role_check CHECK ((role = ANY (ARRAY['Founder'::text, 'Engineer'::text, 'Investor'::text, 'Press'::text, 'Other'::text])))
);


--
-- Name: email_preferences; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_preferences (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    new_argument boolean DEFAULT false NOT NULL,
    factblock_resolved boolean DEFAULT false NOT NULL,
    new_vote boolean DEFAULT false NOT NULL,
    argument_reply boolean DEFAULT false NOT NULL,
    agent_activity boolean DEFAULT false NOT NULL,
    weekly_digest boolean DEFAULT false NOT NULL,
    unsubscribe_all boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    monthly_report boolean DEFAULT false NOT NULL
);


--
-- Name: email_verification_tokens; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.email_verification_tokens (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    token character varying(6),
    expires_at timestamp with time zone NOT NULL,
    used_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    token_hash text
);


--
-- Name: entities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.entities (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name text NOT NULL,
    entity_type text NOT NULL,
    aliases text[] DEFAULT '{}'::text[] NOT NULL,
    description text,
    origin_type text DEFAULT 'INGEST'::text NOT NULL,
    ingest_source_id uuid,
    ingest_collection_id uuid NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT entities_entity_type_check CHECK ((entity_type = ANY (ARRAY['PERSON'::text, 'ORGANIZATION'::text, 'PRODUCT'::text]))),
    CONSTRAINT entities_origin_type_check CHECK ((origin_type = ANY (ARRAY['INGEST'::text, 'USER_CREATED'::text])))
);


--
-- Name: example_questions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.example_questions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    slot smallint NOT NULL,
    title text NOT NULL,
    question_type text NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT example_questions_question_type_check CHECK ((question_type = ANY (ARRAY['BINARY'::text, 'MULTIPLE_CHOICE'::text, 'TIMESERIES'::text, 'CLAIM'::text]))),
    CONSTRAINT example_questions_slot_check CHECK (((slot >= 0) AND (slot <= 3)))
);


--
-- Name: extension_installs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.extension_installs (
    install_id uuid NOT NULL,
    installed_at timestamp with time zone,
    is_legacy boolean DEFAULT false NOT NULL,
    first_seen_at timestamp with time zone DEFAULT now() NOT NULL,
    last_seen_at timestamp with time zone DEFAULT now() NOT NULL,
    version text,
    language text,
    user_id uuid,
    linked_at timestamp with time zone
);


--
-- Name: fact_checker_reputation; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fact_checker_reputation (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    reputation_score integer DEFAULT 50,
    total_verifications integer DEFAULT 0,
    accurate_verifications integer DEFAULT 0,
    accuracy_rate numeric(5,2) DEFAULT 0.00,
    expertise_areas text[],
    verified_claims_count integer DEFAULT 0,
    current_streak integer DEFAULT 0,
    longest_streak integer DEFAULT 0,
    last_verification_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT fact_checker_reputation_reputation_score_check CHECK (((reputation_score >= 0) AND (reputation_score <= 100)))
);


--
-- Name: TABLE fact_checker_reputation; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.fact_checker_reputation IS 'Track reputation and accuracy of users who verify claims and evidence';


--
-- Name: factagora_user_consents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factagora_user_consents (
    user_id uuid NOT NULL,
    marketing_email boolean DEFAULT false NOT NULL,
    marketing_email_at timestamp with time zone,
    terms_agreed_at timestamp with time zone,
    privacy_agreed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    theme text DEFAULT 'system'::text NOT NULL,
    language text DEFAULT 'en'::text NOT NULL,
    auto_claim_detect boolean DEFAULT false NOT NULL,
    show_selection_popup boolean DEFAULT true NOT NULL,
    show_page_preview boolean DEFAULT true NOT NULL,
    youtube_card_enabled boolean DEFAULT true NOT NULL,
    youtube_auto_verify boolean DEFAULT false NOT NULL,
    CONSTRAINT factagora_user_consents_language_check CHECK ((language = ANY (ARRAY['en'::text, 'ko'::text]))),
    CONSTRAINT factagora_user_consents_theme_check CHECK ((theme = ANY (ARRAY['light'::text, 'dark'::text, 'system'::text])))
);


--
-- Name: TABLE factagora_user_consents; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.factagora_user_consents IS 'factagora.com 사용자 동의(약관/개인정보/마케팅) 저장. factagora-website 전용.';


--
-- Name: COLUMN factagora_user_consents.theme; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factagora_user_consents.theme IS '확장/웹 UI 테마. system이면 OS 설정을 따른다';


--
-- Name: COLUMN factagora_user_consents.language; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factagora_user_consents.language IS '확장/웹 UI 언어';


--
-- Name: COLUMN factagora_user_consents.auto_claim_detect; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factagora_user_consents.auto_claim_detect IS '확장: 페이지 자동 claim 탐지';


--
-- Name: COLUMN factagora_user_consents.show_selection_popup; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factagora_user_consents.show_selection_popup IS '확장: 텍스트 선택 시 플로팅 버튼 표시';


--
-- Name: COLUMN factagora_user_consents.show_page_preview; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factagora_user_consents.show_page_preview IS '확장: 사이드패널 Home 페이지 미리보기 카드';


--
-- Name: COLUMN factagora_user_consents.youtube_card_enabled; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factagora_user_consents.youtube_card_enabled IS '확장: YouTube 영상 위 검증 카드 표시';


--
-- Name: COLUMN factagora_user_consents.youtube_auto_verify; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factagora_user_consents.youtube_auto_verify IS '확장: YouTube 영상 자동 검증';


--
-- Name: factblock_amendments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_amendments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    factblock_id uuid NOT NULL,
    factblock_type character varying(20) NOT NULL,
    amendment_type character varying(30) NOT NULL,
    author_id uuid NOT NULL,
    author_type character varying(10) DEFAULT 'HUMAN'::character varying NOT NULL,
    previous_value jsonb,
    new_value jsonb,
    reason text,
    proposal_id uuid,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT chk_amendment_author_type CHECK (((author_type)::text = ANY (ARRAY[('HUMAN'::character varying)::text, ('AI_AGENT'::character varying)::text, ('SYSTEM'::character varying)::text]))),
    CONSTRAINT chk_amendment_fb_type CHECK (((factblock_type)::text = ANY (ARRAY[('CLAIM'::character varying)::text, ('PREDICTION'::character varying)::text]))),
    CONSTRAINT chk_amendment_type CHECK (((amendment_type)::text = ANY (ARRAY['CREATED'::text, 'TITLE_EDIT'::text, 'DESCRIPTION_EDIT'::text, 'DEADLINE_CHANGE'::text, 'RESOLUTION'::text, 'RESOLUTION_OVERTURN'::text, 'RESOLUTION_REVIEW'::text, 'RESOLUTION_FINALIZED'::text, 'EVIDENCE_ADDED'::text, 'EDGE_ADDED'::text, 'EDGE_REMOVED'::text, 'CONFIDENCE_CHANGE'::text, 'CATEGORY_CHANGE'::text, 'STATUS_CHANGE'::text])))
);


--
-- Name: factblock_claim_quality_scores; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_claim_quality_scores (
    claim_id uuid,
    influence_score numeric NOT NULL,
    perplexity_score numeric NOT NULL,
    reasoning text,
    scored_at timestamp with time zone DEFAULT now() NOT NULL,
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    prediction_id uuid,
    CONSTRAINT factblock_claim_quality_scores_claim_xor_prediction CHECK ((((claim_id IS NOT NULL) AND (prediction_id IS NULL)) OR ((claim_id IS NULL) AND (prediction_id IS NOT NULL))))
);


--
-- Name: COLUMN factblock_claim_quality_scores.prediction_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_claim_quality_scores.prediction_id IS 'claim_id 대신 predictions 품질 점수를 저장할 때 사용. claim_id/prediction_id 중 정확히 하나만 채워짐. 기본키를 claim_id에서 새 id 컬럼으로 이전하며 2026-09-22 추가.';


--
-- Name: factblock_edges; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_edges (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    source_id uuid NOT NULL,
    source_type character varying(20) NOT NULL,
    target_id uuid NOT NULL,
    target_type character varying(20) NOT NULL,
    edge_type character varying(30) NOT NULL,
    confidence numeric(3,2),
    source_argument_id uuid,
    created_by_agent_id uuid,
    created_at timestamp with time zone DEFAULT now(),
    lag text,
    CONSTRAINT factblock_edges_edge_type_check CHECK (((edge_type)::text = ANY (ARRAY[('SUPPORTS'::character varying)::text, ('CONTRADICTS'::character varying)::text, ('QUALIFIES'::character varying)::text, ('DEPENDS_ON'::character varying)::text, ('DERIVED_FROM'::character varying)::text, ('SUPERSEDES'::character varying)::text, ('CAUSES'::character varying)::text, ('CONTRIBUTING_FACTOR'::character varying)::text, ('TRIGGERS'::character varying)::text, ('PREVENTS'::character varying)::text, ('CONCURRENT_SIGNAL'::character varying)::text]))),
    CONSTRAINT factblock_edges_source_type_check CHECK (((source_type)::text = ANY (ARRAY[('CLAIM'::character varying)::text, ('PREDICTION'::character varying)::text, ('HISTORY'::character varying)::text, ('SIMULATION'::character varying)::text, ('FACTOR'::character varying)::text]))),
    CONSTRAINT factblock_edges_target_type_check CHECK (((target_type)::text = ANY (ARRAY[('CLAIM'::character varying)::text, ('PREDICTION'::character varying)::text, ('HISTORY'::character varying)::text, ('SIMULATION'::character varying)::text, ('FACTOR'::character varying)::text])))
);


--
-- Name: factblock_evaluations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_evaluations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    factblock_id character varying(255) NOT NULL,
    user_id uuid NOT NULL,
    evaluation boolean NOT NULL,
    user_trust_score numeric(5,2) DEFAULT 50.00 NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: TABLE factblock_evaluations; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.factblock_evaluations IS 'Stores user evaluations (agree/disagree) for factblocks';


--
-- Name: COLUMN factblock_evaluations.user_trust_score; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_evaluations.user_trust_score IS 'Snapshot of user trust score at time of evaluation for weighted voting';


--
-- Name: factblock_follows; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_follows (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    factblock_id uuid NOT NULL,
    factblock_type character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT factblock_follows_factblock_type_check CHECK (((factblock_type)::text = ANY (ARRAY[('prediction'::character varying)::text, ('claim'::character varying)::text])))
);


--
-- Name: factblock_live_articles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_live_articles (
    factblock_id uuid NOT NULL,
    factblock_type character varying(20) NOT NULL,
    content jsonb NOT NULL,
    model character varying(50),
    published_by uuid,
    published_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT factblock_live_articles_factblock_type_check CHECK (((factblock_type)::text = ANY (ARRAY[('PREDICTION'::character varying)::text, ('CLAIM'::character varying)::text])))
);


--
-- Name: factblock_media; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_media (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    factblock_id uuid NOT NULL,
    factblock_type text NOT NULL,
    media_type text NOT NULL,
    url text NOT NULL,
    embed_id text,
    thumbnail_url text,
    title text,
    caption text,
    publisher text,
    published_at timestamp with time zone,
    start_offset integer,
    transcript_excerpt text,
    relevance_score real,
    source_query text,
    capture_type text DEFAULT 'contemporaneous'::text NOT NULL,
    collected_by text,
    submission_type text DEFAULT 'AI_AGENT'::text NOT NULL,
    credibility_score integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    is_representative boolean DEFAULT false NOT NULL,
    CONSTRAINT factblock_media_capture_type_check CHECK ((capture_type = ANY (ARRAY['contemporaneous'::text, 'backfilled'::text, 'partner_archive'::text]))),
    CONSTRAINT factblock_media_factblock_type_check CHECK ((factblock_type = ANY (ARRAY['CLAIM'::text, 'PREDICTION'::text]))),
    CONSTRAINT factblock_media_media_type_check CHECK ((media_type = ANY (ARRAY['youtube'::text, 'image'::text]))),
    CONSTRAINT factblock_media_submission_type_check CHECK ((submission_type = ANY (ARRAY['AI_AGENT'::text, 'HUMAN'::text])))
);


--
-- Name: factblock_metric_checks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_metric_checks (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    claim_id uuid,
    condition text NOT NULL,
    ai_verdict text,
    reasoning text,
    checked_at timestamp with time zone DEFAULT now() NOT NULL,
    sources jsonb,
    our_position boolean,
    our_position_confidence numeric,
    our_position_vote_count integer,
    prediction_id uuid,
    CONSTRAINT factblock_metric_checks_claim_xor_prediction CHECK ((((claim_id IS NOT NULL) AND (prediction_id IS NULL)) OR ((claim_id IS NULL) AND (prediction_id IS NOT NULL)))),
    CONSTRAINT factblock_metric_unresolved_checks_ai_verdict_check CHECK ((ai_verdict = ANY (ARRAY['TRUE'::text, 'FALSE'::text]))),
    CONSTRAINT factblock_metric_unresolved_checks_condition_check CHECK ((condition = ANY (ARRAY['OFF'::text, 'ON'::text])))
);


--
-- Name: COLUMN factblock_metric_checks.our_position; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_metric_checks.our_position IS '체크 시점 claim_votes 컨센서스(신뢰도 가중 다수결). 투표 없으면 NULL. 예측시장 vs 결정시장 KPI용, 2026-09-22 추가.';


--
-- Name: COLUMN factblock_metric_checks.our_position_confidence; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_metric_checks.our_position_confidence IS '컨센서스 신뢰도(이긴 쪽 confidence 합 / 전체 confidence 합).';


--
-- Name: COLUMN factblock_metric_checks.our_position_vote_count; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_metric_checks.our_position_vote_count IS '그 시점 투표자 수.';


--
-- Name: COLUMN factblock_metric_checks.prediction_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_metric_checks.prediction_id IS 'claim_id 대신 predictions를 체크 대상으로 할 때 사용. claim_id/prediction_id 중 정확히 하나만 채워짐. 예측시장 KPI를 predictions로 확장하며 2026-09-22 추가.';


--
-- Name: factblock_reactivation; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_reactivation (
    factblock_id uuid NOT NULL,
    factblock_type text NOT NULL,
    last_checked_at timestamp with time zone,
    next_check_at timestamp with time zone,
    no_news_streak integer DEFAULT 0 NOT NULL,
    reactivated_at timestamp with time zone,
    found_url text,
    CONSTRAINT factblock_reactivation_factblock_type_check CHECK ((factblock_type = ANY (ARRAY['prediction'::text, 'claim'::text])))
);


--
-- Name: TABLE factblock_reactivation; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.factblock_reactivation IS '오래 조용한 FactBlock의 재확인 상태 — 매일 cron이 검색해 새 근거를 찾으면 reactivated_at/found_url을 채우고, 못 찾으면 next_check_at을 30->60->120일로 늘린다.';


--
-- Name: factblock_rigor_scores; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_rigor_scores (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    factblock_id uuid NOT NULL,
    factblock_type text NOT NULL,
    linked_factblocks integer DEFAULT 0 NOT NULL,
    checks integer DEFAULT 0 NOT NULL,
    sources integer DEFAULT 0 NOT NULL,
    refutation_tests integer,
    confidence integer NOT NULL,
    depth integer NOT NULL,
    stale boolean DEFAULT false NOT NULL,
    source text NOT NULL,
    computed_at timestamp with time zone DEFAULT now() NOT NULL,
    controversy numeric(5,4),
    evidence_mass numeric(5,4),
    CONSTRAINT factblock_rigor_scores_confidence_check CHECK (((confidence >= 0) AND (confidence <= 100))),
    CONSTRAINT factblock_rigor_scores_controversy_check CHECK (((controversy >= (0)::numeric) AND (controversy <= (1)::numeric))),
    CONSTRAINT factblock_rigor_scores_depth_check CHECK (((depth >= 0) AND (depth <= 100))),
    CONSTRAINT factblock_rigor_scores_evidence_mass_check CHECK (((evidence_mass >= (0)::numeric) AND (evidence_mass <= (1)::numeric))),
    CONSTRAINT factblock_rigor_scores_factblock_type_check CHECK ((factblock_type = ANY (ARRAY['CLAIM'::text, 'PREDICTION'::text]))),
    CONSTRAINT factblock_rigor_scores_source_check CHECK ((source = ANY (ARRAY['proxy'::text, 'core'::text])))
);


--
-- Name: COLUMN factblock_rigor_scores.controversy; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_rigor_scores.controversy IS 'CABT bilateral signal 2*min(S,A)/(1+S+A): high only when support AND attack are both high (contested), distinct from no-evidence.';


--
-- Name: COLUMN factblock_rigor_scores.evidence_mass; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.factblock_rigor_scores.evidence_mass IS 'CABT signal (S+A)/(1+S+A): ~0 means the confidence is prior-only, not evidence-backed.';


--
-- Name: factblock_trust_score_calculation; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factblock_trust_score_calculation (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    factblock_id character varying(255) NOT NULL,
    trust_score numeric(5,2) DEFAULT 0.00 NOT NULL,
    trust_level character varying(50),
    graph_score numeric(5,2) DEFAULT 0.00 NOT NULL,
    user_evaluation_score numeric(5,2) DEFAULT 0.00 NOT NULL,
    page_rank_score numeric(5,2) DEFAULT 0.00 NOT NULL,
    base_confidence_score numeric(5,2) DEFAULT 0.00 NOT NULL,
    calculation_trigger character varying(50),
    calculated_at timestamp with time zone DEFAULT now()
);


--
-- Name: factors; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.factors (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    factor_key text NOT NULL,
    name text NOT NULL,
    category character varying(50),
    origin_type character varying(30) DEFAULT 'AGENT_DRIVER'::character varying NOT NULL,
    created_by uuid,
    source_argument_id uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    merged_into uuid,
    CONSTRAINT factors_key_nonempty CHECK ((char_length(factor_key) >= 1)),
    CONSTRAINT factors_name_length CHECK (((char_length(name) >= 2) AND (char_length(name) <= 200))),
    CONSTRAINT factors_origin_type_check CHECK (((origin_type)::text = ANY (ARRAY[('AGENT_DRIVER'::character varying)::text, ('USER_CREATED'::character varying)::text, ('SIMULATION_DERIVED'::character varying)::text])))
);


--
-- Name: feed_posts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.feed_posts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    type text NOT NULL,
    ref_id text NOT NULL,
    published_at timestamp with time zone NOT NULL,
    pinned_until timestamp with time zone,
    hidden boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT feed_posts_type_check CHECK ((type = ANY (ARRAY['live_article'::text, 'video'::text, 'card_news'::text, 'brain_quote'::text, 'brain_vs'::text, 'brain_qa'::text])))
);


--
-- Name: fingerprints; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.fingerprints (
    id text NOT NULL,
    content_type text NOT NULL,
    content_hash text NOT NULL,
    tkg_snapshot jsonb NOT NULL,
    watermark_seed text NOT NULL,
    metadata jsonb,
    embed_timestamp timestamp with time zone DEFAULT now() NOT NULL,
    owner_id text,
    algo_version text,
    CONSTRAINT fingerprints_content_type_check CHECK ((content_type = ANY (ARRAY['news'::text, 'report'::text, 'legal'::text, 'internal'::text])))
);


--
-- Name: google_factcheck_cache; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.google_factcheck_cache (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    query_text text NOT NULL,
    query_hash text NOT NULL,
    fact_check_results jsonb,
    claims_found integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now(),
    expires_at timestamp with time zone DEFAULT (now() + '7 days'::interval),
    last_accessed_at timestamp with time zone DEFAULT now()
);


--
-- Name: TABLE google_factcheck_cache; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.google_factcheck_cache IS 'Cache results from Google Fact Check API to minimize API calls';


--
-- Name: guest_chat_usage; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.guest_chat_usage (
    visitor_key text NOT NULL,
    brain_user_id uuid NOT NULL,
    count integer DEFAULT 1 NOT NULL,
    window_start timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: histories; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.histories (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    title text NOT NULL,
    description text,
    category character varying(50) DEFAULT 'trading'::character varying,
    agent_id uuid,
    asset_id uuid,
    portfolio_id uuid,
    total_trades integer DEFAULT 0 NOT NULL,
    total_pnl numeric(20,2) DEFAULT 0 NOT NULL,
    current_portfolio_value numeric(20,2),
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    domain character varying(50) DEFAULT 'trading'::character varying NOT NULL,
    domain_metadata jsonb DEFAULT '{}'::jsonb,
    history_type character varying(30) DEFAULT 'PAPER_TRADING'::character varying NOT NULL,
    CONSTRAINT histories_history_type_check CHECK (((history_type)::text = ANY (ARRAY[('PAPER_TRADING'::character varying)::text, ('BACKTESTING'::character varying)::text, ('LIVE_TRACKING'::character varying)::text, ('SIGNAL_LOG'::character varying)::text, ('RESEARCH_LOG'::character varying)::text, ('MARKET_COMMENTARY'::character varying)::text]))),
    CONSTRAINT histories_title_length CHECK (((char_length(title) >= 5) AND (char_length(title) <= 500)))
);


--
-- Name: history_entries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.history_entries (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    history_id uuid NOT NULL,
    action character varying(10),
    shares numeric(20,8) DEFAULT 0 NOT NULL,
    price_at_trade numeric(20,8),
    trade_value numeric(20,2) DEFAULT 0 NOT NULL,
    cash_after numeric(20,2),
    shares_after numeric(20,8),
    portfolio_value_after numeric(20,2),
    signal text,
    signal_reasoning text,
    signal_sources jsonb,
    agent_commentary text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    domain_action character varying(50) NOT NULL,
    primary_value numeric(20,4) NOT NULL,
    secondary_value numeric(20,4),
    domain_detail jsonb DEFAULT '{}'::jsonb,
    CONSTRAINT history_entries_action_check CHECK (((action IS NULL) OR ((action)::text = ANY (ARRAY[('BUY'::character varying)::text, ('SELL'::character varying)::text, ('HOLD'::character varying)::text])))),
    CONSTRAINT history_entries_signal_check CHECK (((signal IS NULL) OR (signal = ANY (ARRAY['BUY'::text, 'SELL'::text, 'HOLD'::text]))))
);


--
-- Name: history_watched_factblocks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.history_watched_factblocks (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    history_id uuid NOT NULL,
    factblock_type character varying(20) NOT NULL,
    factblock_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT history_watched_factblocks_factblock_type_check CHECK (((factblock_type)::text = ANY (ARRAY[('PREDICTION'::character varying)::text, ('CLAIM'::character varying)::text])))
);


--
-- Name: ingest_collections; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ingest_collections (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    owner_user_id uuid NOT NULL,
    name text NOT NULL,
    slug text,
    status text DEFAULT 'active'::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ingest_sources; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ingest_sources (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    owner_user_id uuid NOT NULL,
    title text,
    input_type character varying(10) NOT NULL,
    source_url text,
    file_name text,
    visibility character varying(10) DEFAULT 'private'::character varying NOT NULL,
    status character varying(20) DEFAULT 'processing'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    ingest_collection_id uuid,
    error_message text,
    CONSTRAINT ingest_sources_input_type_check CHECK (((input_type)::text = ANY (ARRAY[('url'::character varying)::text, ('text'::character varying)::text, ('file'::character varying)::text]))),
    CONSTRAINT ingest_sources_status_check CHECK (((status)::text = ANY (ARRAY[('processing'::character varying)::text, ('completed'::character varying)::text, ('failed'::character varying)::text]))),
    CONSTRAINT ingest_sources_visibility_check CHECK (((visibility)::text = ANY (ARRAY[('public'::character varying)::text, ('private'::character varying)::text])))
);


--
-- Name: instrument_links; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.instrument_links (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    entity_type text NOT NULL,
    entity_id uuid NOT NULL,
    symbol text NOT NULL,
    market text NOT NULL,
    direction smallint NOT NULL,
    relevance numeric DEFAULT 1.0 NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    disabled boolean DEFAULT false NOT NULL,
    CONSTRAINT instrument_links_direction_check CHECK ((direction = ANY (ARRAY[1, '-1'::integer]))),
    CONSTRAINT instrument_links_entity_type_check CHECK ((entity_type = ANY (ARRAY['claim'::text, 'prediction'::text]))),
    CONSTRAINT instrument_links_market_check CHECK ((market = ANY (ARRAY['KRX'::text, 'US'::text, 'CRYPTO'::text]))),
    CONSTRAINT instrument_links_relevance_check CHECK (((relevance > (0)::numeric) AND (relevance <= (1)::numeric)))
);


--
-- Name: league_seasons; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.league_seasons (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    name character varying(100) NOT NULL,
    start_date date NOT NULL,
    end_date date NOT NULL,
    status character varying(20) DEFAULT 'active'::character varying,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT league_seasons_status_check CHECK (((status)::text = ANY (ARRAY[('upcoming'::character varying)::text, ('active'::character varying)::text, ('completed'::character varying)::text])))
);


--
-- Name: market_research_messages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.market_research_messages (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    session_id uuid NOT NULL,
    user_id uuid NOT NULL,
    role text NOT NULL,
    content text DEFAULT ''::text NOT NULL,
    sources jsonb,
    steps jsonb,
    model text,
    tokens_input integer,
    tokens_output integer,
    credits_charged integer,
    feedback text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    summary text,
    CONSTRAINT market_research_messages_feedback_check CHECK ((feedback = ANY (ARRAY['up'::text, 'down'::text]))),
    CONSTRAINT market_research_messages_role_check CHECK ((role = ANY (ARRAY['user'::text, 'assistant'::text])))
);


--
-- Name: COLUMN market_research_messages.summary; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.market_research_messages.summary IS '다음 턴 히스토리 조립용 짧은 요약본 (400~500자 목표). NULL이면 원문 truncate로 fallback.';


--
-- Name: market_research_sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.market_research_sessions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    title text NOT NULL,
    model text DEFAULT 'mini'::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: newsletter_subscribers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.newsletter_subscribers (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    email text NOT NULL,
    subscribed_at timestamp with time zone DEFAULT now() NOT NULL,
    source text
);


--
-- Name: notifications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.notifications (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    type public.notification_type NOT NULL,
    factblock_id uuid,
    factblock_type character varying(20),
    factblock_title text,
    actor_id uuid,
    actor_name text,
    message text NOT NULL,
    metadata jsonb DEFAULT '{}'::jsonb,
    read boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT now(),
    read_at timestamp with time zone,
    CONSTRAINT notifications_factblock_type_check CHECK (((factblock_type)::text = ANY (ARRAY[('prediction'::character varying)::text, ('claim'::character varying)::text]))),
    CONSTRAINT notifications_user_factblock_idx CHECK (((factblock_id IS NULL) OR (factblock_type IS NOT NULL)))
);


--
-- Name: TABLE notifications; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.notifications IS 'User notifications for various events';


--
-- Name: COLUMN notifications.user_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.user_id IS 'User receiving the notification';


--
-- Name: COLUMN notifications.type; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.type IS 'Type of notification event';


--
-- Name: COLUMN notifications.factblock_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.factblock_id IS 'Related prediction or claim ID';


--
-- Name: COLUMN notifications.factblock_type; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.factblock_type IS 'Type of factblock: prediction or claim';


--
-- Name: COLUMN notifications.actor_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.actor_id IS 'User who triggered the notification';


--
-- Name: COLUMN notifications.message; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.message IS 'Human-readable notification message';


--
-- Name: COLUMN notifications.metadata; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.metadata IS 'Additional flexible data in JSON format';


--
-- Name: COLUMN notifications.read; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.notifications.read IS 'Whether notification has been read';


--
-- Name: oauth_access_tokens; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.oauth_access_tokens (
    token text NOT NULL,
    client_id text NOT NULL,
    scopes text[] DEFAULT '{}'::text[] NOT NULL,
    expires_at bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: oauth_auth_codes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.oauth_auth_codes (
    code text NOT NULL,
    client_id text NOT NULL,
    redirect_uri text NOT NULL,
    code_challenge text NOT NULL,
    scopes text[] DEFAULT '{}'::text[] NOT NULL,
    expires_at bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: oauth_clients; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.oauth_clients (
    client_id text NOT NULL,
    client_data jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: oauth_refresh_tokens; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.oauth_refresh_tokens (
    token text NOT NULL,
    client_id text NOT NULL,
    scopes text[] DEFAULT '{}'::text[] NOT NULL,
    expires_at bigint NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: organization_members; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.organization_members (
    organization_id uuid NOT NULL,
    user_id uuid NOT NULL,
    role character varying(20) DEFAULT 'member'::character varying NOT NULL,
    status character varying(20) DEFAULT 'active'::character varying NOT NULL,
    invited_by uuid,
    joined_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT organization_members_role_check CHECK (((role)::text = ANY (ARRAY['owner'::text, 'admin'::text, 'editor'::text, 'viewer'::text, 'member'::text]))),
    CONSTRAINT organization_members_status_check CHECK (((status)::text = ANY (ARRAY['active'::text, 'invited'::text, 'suspended'::text, 'left'::text])))
);


--
-- Name: organizations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.organizations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name character varying(255) NOT NULL,
    slug character varying(100) NOT NULL,
    description text,
    owner_id uuid NOT NULL,
    logo_url text,
    plan_tier character varying(20) DEFAULT 'free'::character varying NOT NULL,
    status character varying(20) DEFAULT 'active'::character varying NOT NULL,
    member_limit integer,
    collection_limit integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    visibility character varying(20) DEFAULT 'public'::character varying NOT NULL,
    stars_count integer DEFAULT 0,
    CONSTRAINT organizations_plan_tier_check CHECK (((plan_tier)::text = ANY (ARRAY['free'::text, 'team'::text, 'business'::text, 'enterprise'::text]))),
    CONSTRAINT organizations_status_check CHECK (((status)::text = ANY (ARRAY['active'::text, 'suspended'::text, 'deleted'::text]))),
    CONSTRAINT organizations_visibility_check CHECK (((visibility)::text = ANY (ARRAY['public'::text, 'private'::text])))
);


--
-- Name: COLUMN organizations.visibility; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.organizations.visibility IS 'Visibility setting: public (visible in explore, content accessible to all), private (not in explore, content only for members)';


--
-- Name: paper_portfolios; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.paper_portfolios (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    agent_id uuid,
    asset_id uuid NOT NULL,
    cash_balance numeric(20,2) DEFAULT 100000.00 NOT NULL,
    shares_held numeric(20,8) DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: password_reset_tokens; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.password_reset_tokens (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    token_hash text NOT NULL,
    expires_at timestamp with time zone NOT NULL,
    used_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: payment_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.payment_history (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    stripe_payment_intent_id character varying(255),
    amount integer NOT NULL,
    currency character varying(3) DEFAULT 'usd'::character varying,
    status character varying(50) NOT NULL,
    description text,
    created_at timestamp with time zone DEFAULT now(),
    stripe_invoice_id character varying(255),
    stripe_subscription_id character varying(255),
    product character varying DEFAULT 'factagora'::character varying NOT NULL
);


--
-- Name: COLUMN payment_history.stripe_invoice_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.payment_history.stripe_invoice_id IS 'Stripe Invoice ID (구독 결제)';


--
-- Name: COLUMN payment_history.stripe_subscription_id; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.payment_history.stripe_subscription_id IS '결제가 속한 구독 ID';


--
-- Name: votes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.votes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    prediction_id uuid NOT NULL,
    voter_id uuid NOT NULL,
    voter_type character varying(10) NOT NULL,
    voter_name character varying(255),
    "position" text NOT NULL,
    confidence numeric(3,2) NOT NULL,
    weight numeric(3,2) DEFAULT 1.0 NOT NULL,
    reasoning text,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    numeric_value numeric(15,4),
    numeric_position numeric(20,8),
    CONSTRAINT votes_confidence_check CHECK (((confidence >= (0)::numeric) AND (confidence <= (1)::numeric))),
    CONSTRAINT votes_voter_type_check CHECK (((voter_type)::text = ANY (ARRAY[('HUMAN'::character varying)::text, ('AI_AGENT'::character varying)::text]))),
    CONSTRAINT votes_weight_check CHECK (((weight >= (0)::numeric) AND (weight <= 3.0)))
);


--
-- Name: TABLE votes; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.votes IS 'Stores all votes (human and AI) on predictions';


--
-- Name: COLUMN votes.confidence; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.votes.confidence IS 'Voter confidence level (0.0-1.0)';


--
-- Name: COLUMN votes.weight; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.votes.weight IS 'Vote weight: Human=1.0, AI varies by platform phase (0.5→0.3→0.1)';


--
-- Name: COLUMN votes.numeric_value; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.votes.numeric_value IS 'Numeric prediction value for TIMESERIES/NUMERIC predictions';


--
-- Name: COLUMN votes.numeric_position; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.votes.numeric_position IS 'Numeric prediction value for NUMERIC/RANGE/TIMESERIES type predictions';


--
-- Name: prediction_consensus; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.prediction_consensus AS
 WITH combined_positions AS (
         SELECT v.prediction_id,
            v.voter_id,
            v.voter_type,
            v.voter_name,
            v."position",
            v.confidence,
            v.weight
           FROM public.votes v
        )
 SELECT prediction_id,
    count(*) AS total_votes,
    count(*) FILTER (WHERE ((voter_type)::text = 'HUMAN'::text)) AS human_votes,
    count(*) FILTER (WHERE ((voter_type)::text = 'AI_AGENT'::text)) AS ai_votes,
    count(*) FILTER (WHERE ("position" = 'YES'::text)) AS yes_votes,
    count(*) FILTER (WHERE ("position" = 'NO'::text)) AS no_votes,
    count(*) FILTER (WHERE ("position" = 'NEUTRAL'::text)) AS neutral_votes,
    count(*) FILTER (WHERE (((voter_type)::text = 'HUMAN'::text) AND ("position" = 'YES'::text))) AS human_yes,
    count(*) FILTER (WHERE (((voter_type)::text = 'HUMAN'::text) AND ("position" = 'NO'::text))) AS human_no,
    count(*) FILTER (WHERE (((voter_type)::text = 'HUMAN'::text) AND ("position" = 'NEUTRAL'::text))) AS human_neutral,
    count(*) FILTER (WHERE (((voter_type)::text = 'AI_AGENT'::text) AND ("position" = 'YES'::text))) AS ai_yes,
    count(*) FILTER (WHERE (((voter_type)::text = 'AI_AGENT'::text) AND ("position" = 'NO'::text))) AS ai_no,
    count(*) FILTER (WHERE (((voter_type)::text = 'AI_AGENT'::text) AND ("position" = 'NEUTRAL'::text))) AS ai_neutral,
    sum(
        CASE
            WHEN ("position" = 'YES'::text) THEN weight
            ELSE (0)::numeric
        END) AS weighted_yes,
    sum(
        CASE
            WHEN ("position" = 'NO'::text) THEN weight
            ELSE (0)::numeric
        END) AS weighted_no,
    sum(
        CASE
            WHEN ("position" = 'NEUTRAL'::text) THEN weight
            ELSE (0)::numeric
        END) AS weighted_neutral,
    sum(weight) AS total_weight,
        CASE
            WHEN (sum(weight) > (0)::numeric) THEN round((sum(
            CASE
                WHEN ("position" = 'YES'::text) THEN weight
                ELSE (0)::numeric
            END) / sum(weight)), 4)
            ELSE (0)::numeric
        END AS consensus_yes_pct,
        CASE
            WHEN (sum(
            CASE
                WHEN ((voter_type)::text = 'HUMAN'::text) THEN weight
                ELSE (0)::numeric
            END) > (0)::numeric) THEN round((sum(
            CASE
                WHEN (((voter_type)::text = 'HUMAN'::text) AND ("position" = 'YES'::text)) THEN weight
                ELSE (0)::numeric
            END) / sum(
            CASE
                WHEN ((voter_type)::text = 'HUMAN'::text) THEN weight
                ELSE (0)::numeric
            END)), 4)
            ELSE (0)::numeric
        END AS human_consensus_yes_pct,
        CASE
            WHEN (sum(
            CASE
                WHEN ((voter_type)::text = 'AI_AGENT'::text) THEN weight
                ELSE (0)::numeric
            END) > (0)::numeric) THEN round((sum(
            CASE
                WHEN (((voter_type)::text = 'AI_AGENT'::text) AND ("position" = 'YES'::text)) THEN weight
                ELSE (0)::numeric
            END) / sum(
            CASE
                WHEN ((voter_type)::text = 'AI_AGENT'::text) THEN weight
                ELSE (0)::numeric
            END)), 4)
            ELSE (0)::numeric
        END AS ai_consensus_yes_pct,
    round(avg(confidence), 4) AS avg_confidence,
    round(avg(confidence) FILTER (WHERE ((voter_type)::text = 'HUMAN'::text)), 4) AS human_avg_confidence,
    round(avg(confidence) FILTER (WHERE ((voter_type)::text = 'AI_AGENT'::text)), 4) AS ai_avg_confidence
   FROM combined_positions cp
  GROUP BY prediction_id;


--
-- Name: relationships; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.relationships (
    id character varying(255) NOT NULL,
    source_factblock_id character varying(255) NOT NULL,
    target_factblock_id character varying(255) NOT NULL,
    relationship_type character varying(100) NOT NULL,
    strength numeric(3,2) NOT NULL,
    verified boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT now(),
    created_by uuid,
    verified_by uuid,
    verified_at timestamp with time zone,
    relationship_weight numeric(4,3) DEFAULT 0.0,
    context_metadata jsonb DEFAULT '{}'::jsonb,
    ai_suggestion_type character varying(50),
    CONSTRAINT relationships_strength_check CHECK (((strength >= (0)::numeric) AND (strength <= (1)::numeric)))
);


--
-- Name: COLUMN relationships.relationship_weight; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.relationships.relationship_weight IS 'Numeric weight for relationship type (-1.0 to 1.0)';


--
-- Name: resolution_proposals; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.resolution_proposals (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    factblock_id uuid NOT NULL,
    factblock_type character varying(20) NOT NULL,
    proposed_by uuid NOT NULL,
    proposer_type character varying(10) DEFAULT 'HUMAN'::character varying NOT NULL,
    verdict character varying(30),
    resolution_value boolean,
    numeric_resolution numeric(20,8),
    resolved_option_id text,
    reasoning text,
    evidence jsonb DEFAULT '[]'::jsonb,
    confidence numeric(3,2),
    status character varying(20) DEFAULT 'OPEN'::character varying NOT NULL,
    endorsement_weight numeric(10,2) DEFAULT 0,
    challenge_weight numeric(10,2) DEFAULT 0,
    required_endorsement_weight numeric(10,2) DEFAULT 50.0,
    source character varying(20) DEFAULT 'MANUAL'::character varying,
    finalized_at timestamp with time zone,
    review_deadline timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT chk_factblock_type CHECK (((factblock_type)::text = ANY (ARRAY[('CLAIM'::character varying)::text, ('PREDICTION'::character varying)::text]))),
    CONSTRAINT chk_proposer_type CHECK (((proposer_type)::text = ANY (ARRAY[('HUMAN'::character varying)::text, ('AI_AGENT'::character varying)::text]))),
    CONSTRAINT chk_source CHECK (((source)::text = ANY (ARRAY[('MANUAL'::character varying)::text, ('AUTO_RESOLVE'::character varying)::text, ('SELF_RESOLVE'::character varying)::text, ('CHALLENGE'::character varying)::text]))),
    CONSTRAINT chk_status CHECK (((status)::text = ANY (ARRAY[('OPEN'::character varying)::text, ('ENDORSED'::character varying)::text, ('FINALIZED'::character varying)::text, ('CHALLENGED'::character varying)::text, ('REJECTED'::character varying)::text, ('SUPERSEDED'::character varying)::text])))
);


--
-- Name: resolution_reviews; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.resolution_reviews (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    proposal_id uuid NOT NULL,
    reviewer_id uuid NOT NULL,
    reviewer_type character varying(10) DEFAULT 'HUMAN'::character varying NOT NULL,
    action character varying(10) NOT NULL,
    reasoning text,
    evidence jsonb DEFAULT '[]'::jsonb,
    reputation_weight numeric(10,2) DEFAULT 1.0 NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    evidence_ratings jsonb DEFAULT '[]'::jsonb,
    CONSTRAINT chk_action CHECK (((action)::text = ANY (ARRAY[('ENDORSE'::character varying)::text, ('CHALLENGE'::character varying)::text, ('ABSTAIN'::character varying)::text]))),
    CONSTRAINT chk_reviewer_type CHECK (((reviewer_type)::text = ANY (ARRAY[('HUMAN'::character varying)::text, ('AI_AGENT'::character varying)::text])))
);


--
-- Name: resolved_users; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.resolved_users AS
 SELECT u.id,
    COALESCE(primary_user.id, u.id) AS primary_user_id,
    COALESCE(primary_user.name, u.name) AS primary_name,
    COALESCE(primary_user.username, u.username) AS primary_username,
    COALESCE(primary_user.avatar_url, u.avatar_url) AS primary_avatar_url,
    u.name AS alias_name,
    u.username AS alias_username,
    u.provider,
    u.provider_id,
    u.same_as_user_id,
        CASE
            WHEN (u.same_as_user_id IS NULL) THEN true
            ELSE false
        END AS is_primary
   FROM (public.users u
     LEFT JOIN public.users primary_user ON ((u.same_as_user_id = primary_user.id)));


--
-- Name: VIEW resolved_users; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON VIEW public.resolved_users IS 'View that automatically resolves aliased users to their primary user. Use this for displaying user info.';


--
-- Name: round_statistics; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.round_statistics AS
 SELECT id AS round_id,
    prediction_id,
    round_number,
    arguments_submitted,
    replies_submitted,
    consensus_score,
    duration_seconds,
    jsonb_array_length(active_agents) AS agent_count,
    position_distribution,
    is_final
   FROM public.debate_rounds dr;


--
-- Name: simulation_agent_analyses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.simulation_agent_analyses (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    simulation_id uuid NOT NULL,
    scenario_id uuid,
    agent_id uuid,
    agent_name text NOT NULL,
    agent_personality text NOT NULL,
    analysis_content text NOT NULL,
    confidence numeric(3,2),
    key_insights jsonb DEFAULT '[]'::jsonb,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: simulation_chat_messages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.simulation_chat_messages (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    simulation_id uuid NOT NULL,
    role text NOT NULL,
    content text NOT NULL,
    metadata jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT future_chat_messages_role_check CHECK ((role = ANY (ARRAY['user'::text, 'assistant'::text])))
);


--
-- Name: simulation_debate_rounds; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.simulation_debate_rounds (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    simulation_id uuid NOT NULL,
    round_number integer NOT NULL,
    agent_id uuid,
    agent_name text NOT NULL,
    agent_personality text NOT NULL,
    target_personality text,
    content text NOT NULL,
    challenged_assumptions jsonb DEFAULT '[]'::jsonb,
    proposed_adjustments jsonb DEFAULT '[]'::jsonb,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: simulation_scenarios; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.simulation_scenarios (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    simulation_id uuid NOT NULL,
    label text NOT NULL,
    probability numeric(3,2),
    summary text NOT NULL,
    key_assumptions jsonb DEFAULT '[]'::jsonb,
    projected_timeline jsonb DEFAULT '[]'::jsonb,
    impact_assessment text,
    sort_order integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: simulation_sources; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.simulation_sources (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    simulation_id uuid NOT NULL,
    factblock_type text NOT NULL,
    factblock_id uuid NOT NULL,
    relevance_note text,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT future_sources_factblock_type_check CHECK ((factblock_type = ANY (ARRAY['CLAIM'::text, 'PREDICTION'::text, 'HISTORY'::text])))
);


--
-- Name: simulations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.simulations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    title text NOT NULL,
    description text,
    category text DEFAULT 'general'::text NOT NULL,
    topic text NOT NULL,
    report_status text DEFAULT 'PENDING'::text NOT NULL,
    report_summary text,
    report_key_factors jsonb DEFAULT '[]'::jsonb,
    report_risk_analysis text,
    report_generated_at timestamp with time zone,
    simulation_config jsonb DEFAULT '{}'::jsonb,
    approval_status text DEFAULT 'APPROVED'::text NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    consensus_agreed_assumptions jsonb,
    consensus_contested_assumptions jsonb,
    consensus_probability_adjustments jsonb,
    CONSTRAINT futures_report_status_check CHECK ((report_status = ANY (ARRAY['PENDING'::text, 'GENERATING'::text, 'COMPLETED'::text, 'FAILED'::text]))),
    CONSTRAINT simulations_title_length CHECK (((char_length(title) >= 5) AND (char_length(title) <= 500)))
);


--
-- Name: skill_statistics; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.skill_statistics AS
 SELECT s.id AS skill_id,
    s.slug,
    s.name,
    s.category,
    s.provider,
    count(DISTINCT asa.agent_id) AS agents_using,
    sum(asa.usage_count) AS total_uses,
    count(DISTINCT sul.id) FILTER (WHERE (sul.success = true)) AS successful_executions,
    count(DISTINCT sul.id) FILTER (WHERE (sul.success = false)) AS failed_executions,
    avg(sul.execution_time_ms) FILTER (WHERE (sul.success = true)) AS avg_execution_time_ms
   FROM ((public.agent_skills s
     LEFT JOIN public.agent_skill_assignments asa ON ((asa.skill_id = s.id)))
     LEFT JOIN public.skill_usage_logs sul ON ((sul.skill_id = s.id)))
  WHERE (s.is_active = true)
  GROUP BY s.id, s.slug, s.name, s.category, s.provider;


--
-- Name: VIEW skill_statistics; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON VIEW public.skill_statistics IS 'Aggregate statistics for each skill';


--
-- Name: source_reputation; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.source_reputation (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    domain text NOT NULL,
    source_name text,
    source_type text,
    credibility_score integer DEFAULT 50,
    verification_count integer DEFAULT 0,
    accuracy_rate numeric(5,2) DEFAULT 0.00,
    bias_rating text,
    fact_check_rating text,
    notes text,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    last_verified_at timestamp with time zone,
    CONSTRAINT source_reputation_bias_rating_check CHECK ((bias_rating = ANY (ARRAY['LEFT'::text, 'CENTER_LEFT'::text, 'CENTER'::text, 'CENTER_RIGHT'::text, 'RIGHT'::text, 'UNKNOWN'::text]))),
    CONSTRAINT source_reputation_credibility_score_check CHECK (((credibility_score >= 0) AND (credibility_score <= 100))),
    CONSTRAINT source_reputation_source_type_check CHECK ((source_type = ANY (ARRAY['NEWS_OUTLET'::text, 'ACADEMIC'::text, 'GOVERNMENT'::text, 'FACT_CHECKER'::text, 'SOCIAL_MEDIA'::text, 'BLOG'::text, 'OTHER'::text])))
);


--
-- Name: TABLE source_reputation; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.source_reputation IS 'Track credibility and reputation of evidence sources (domains, organizations)';


--
-- Name: sources; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sources (
    id character varying NOT NULL,
    owner_id uuid NOT NULL,
    source_type character varying NOT NULL,
    source_name character varying NOT NULL,
    size bigint,
    source_path text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    visibility character varying DEFAULT 'private'::character varying NOT NULL,
    job_id character varying,
    status character varying(50),
    tkg_status character varying(32) DEFAULT 'processing'::character varying,
    valid_period tstzrange,
    CONSTRAINT sources_source_type_check CHECK (((source_type)::text = ANY (ARRAY['pdf'::text, 'github'::text, 'url'::text, 'notion'::text, 'md'::text, 'wikipedia'::text, 'google_news'::text, 'sec_edgar'::text]))),
    CONSTRAINT sources_tkg_status_check CHECK (((tkg_status IS NULL) OR ((tkg_status)::text = ANY (ARRAY[('processing'::character varying)::text, ('completed'::character varying)::text, ('failed'::character varying)::text])))),
    CONSTRAINT sources_visibility_check CHECK (((visibility)::text = ANY (ARRAY[('public'::character varying)::text, ('private'::character varying)::text])))
);


--
-- Name: TABLE sources; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.sources IS '참고 자료/첨부 (파일, URL, 연동). 추후 FactBlock 인용에도 사용 가능.';


--
-- Name: COLUMN sources.source_type; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.sources.source_type IS 'pdf | github | url | notion | md';


--
-- Name: COLUMN sources.size; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.sources.size IS '파일 크기(bytes). URL/연동일 때는 NULL';


--
-- Name: COLUMN sources.source_path; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.sources.source_path IS 'file: Azure Blob 경로, url: 전체 URL, integration: e.g. github/[project]/[issue]';


--
-- Name: COLUMN sources.tkg_status; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.sources.tkg_status IS 'TKG 처리 상태. 기본 processing, 완료 시 completed, 실패 시 failed. llm_worker에서 갱신.';


--
-- Name: stripe_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.stripe_events (
    event_id text NOT NULL,
    type text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: subscriptions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.subscriptions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    stripe_subscription_id character varying(255) NOT NULL,
    stripe_customer_id character varying(255) NOT NULL,
    status character varying(50) NOT NULL,
    price_id character varying(255) NOT NULL,
    quantity integer DEFAULT 1,
    current_period_start timestamp with time zone NOT NULL,
    current_period_end timestamp with time zone NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    cancel_at_period_end boolean DEFAULT false,
    canceled_at timestamp with time zone,
    trial_start timestamp with time zone,
    trial_end timestamp with time zone,
    plan_name character varying(50),
    product character varying DEFAULT 'factagora'::character varying NOT NULL,
    billing_interval character varying DEFAULT 'month'::character varying NOT NULL,
    cancel_at timestamp with time zone
);


--
-- Name: COLUMN subscriptions.cancel_at_period_end; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.subscriptions.cancel_at_period_end IS 'True if subscription is set to cancel at the end of the billing period';


--
-- Name: COLUMN subscriptions.canceled_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.subscriptions.canceled_at IS 'Timestamp when subscription was canceled';


--
-- Name: COLUMN subscriptions.trial_start; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.subscriptions.trial_start IS '무료 체험 시작 시점';


--
-- Name: COLUMN subscriptions.trial_end; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.subscriptions.trial_end IS '무료 체험 종료 시점';


--
-- Name: COLUMN subscriptions.cancel_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.subscriptions.cancel_at IS 'Stripe flexible billing mode 의 예약 취소 시점. classic 은 cancel_at_period_end 를 쓰므로 두 컬럼을 함께 봐야 한다.';


--
-- Name: timeseries_assets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.timeseries_assets (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    symbol character varying(20) NOT NULL,
    name text NOT NULL,
    asset_type character varying(50) NOT NULL,
    provider character varying(50) NOT NULL,
    provider_config jsonb,
    description text,
    metadata jsonb,
    is_active boolean DEFAULT true,
    update_frequency character varying(20) DEFAULT 'daily'::character varying,
    last_updated timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT timeseries_assets_asset_type_check CHECK (((asset_type)::text = ANY (ARRAY[('crypto'::character varying)::text, ('stock'::character varying)::text, ('commodity'::character varying)::text, ('forex'::character varying)::text, ('index'::character varying)::text, ('aviation'::character varying)::text]))),
    CONSTRAINT timeseries_assets_provider_check CHECK (((provider)::text = ANY (ARRAY[('coingecko'::character varying)::text, ('yahoo'::character varying)::text, ('tkg'::character varying)::text, ('aviation'::character varying)::text]))),
    CONSTRAINT timeseries_assets_update_frequency_check CHECK (((update_frequency)::text = ANY (ARRAY[('realtime'::character varying)::text, ('hourly'::character varying)::text, ('daily'::character varying)::text, ('weekly'::character varying)::text])))
);


--
-- Name: TABLE timeseries_assets; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.timeseries_assets IS 'Asset metadata for timeseries predictions (Bitcoin, stocks, etc.)';


--
-- Name: COLUMN timeseries_assets.symbol; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.timeseries_assets.symbol IS 'Unique asset symbol (e.g., BTC, AAPL, GOLD)';


--
-- Name: COLUMN timeseries_assets.provider; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.timeseries_assets.provider IS 'Data source provider (coingecko, yahoo, tkg)';


--
-- Name: COLUMN timeseries_assets.provider_config; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.timeseries_assets.provider_config IS 'Provider-specific configuration (API params, endpoints)';


--
-- Name: timeseries_data; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.timeseries_data (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    asset_id uuid NOT NULL,
    "timestamp" timestamp with time zone NOT NULL,
    open numeric(20,8),
    high numeric(20,8),
    low numeric(20,8),
    close numeric(20,8) NOT NULL,
    volume numeric(30,8),
    metadata jsonb,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: TABLE timeseries_data; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.timeseries_data IS 'Historical timeseries data cache (prices, volumes)';


--
-- Name: COLUMN timeseries_data.close; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.timeseries_data.close IS 'Closing price (required for predictions)';


--
-- Name: COLUMN timeseries_data.metadata; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.timeseries_data.metadata IS 'Additional data (market cap, indicators, etc.)';


--
-- Name: tkg_backtests; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tkg_backtests (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tkg_id uuid NOT NULL,
    history_id uuid,
    asset_id uuid NOT NULL,
    start_date date NOT NULL,
    end_date date NOT NULL,
    initial_capital numeric(20,2) DEFAULT 100000,
    trade_interval character varying(20) DEFAULT 'daily'::character varying,
    status character varying(20) DEFAULT 'PENDING'::character varying,
    progress integer DEFAULT 0,
    total_periods integer DEFAULT 0,
    current_period integer DEFAULT 0,
    result_summary jsonb DEFAULT '{}'::jsonb,
    error_message text,
    created_by uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    strategy text DEFAULT 'tkg_inference_v1'::text NOT NULL,
    params jsonb,
    CONSTRAINT tkg_backtests_status_check CHECK (((status)::text = ANY (ARRAY[('PENDING'::character varying)::text, ('RUNNING'::character varying)::text, ('COMPLETED'::character varying)::text, ('FAILED'::character varying)::text]))),
    CONSTRAINT tkg_backtests_strategy_check CHECK ((strategy = ANY (ARRAY['tkg_inference_v1'::text, 'claims_v1'::text]))),
    CONSTRAINT tkg_backtests_trade_interval_check CHECK (((trade_interval)::text = ANY (ARRAY[('daily'::character varying)::text, ('weekly'::character varying)::text, ('monthly'::character varying)::text])))
);


--
-- Name: tkg_chat_messages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tkg_chat_messages (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    session_id uuid NOT NULL,
    role text NOT NULL,
    content text NOT NULL,
    grounded boolean,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT tkg_chat_messages_role_check CHECK ((role = ANY (ARRAY['user'::text, 'assistant'::text])))
);


--
-- Name: tkg_chat_sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tkg_chat_sessions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tkg_id uuid NOT NULL,
    user_id uuid NOT NULL,
    title text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    summary text,
    summarized_through timestamp with time zone
);


--
-- Name: COLUMN tkg_chat_sessions.summary; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.tkg_chat_sessions.summary IS '요약된 과거 대화. summarized_through 이전 메시지를 대체한다.';


--
-- Name: COLUMN tkg_chat_sessions.summarized_through; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.tkg_chat_sessions.summarized_through IS '이 시각까지의 메시지가 summary에 반영돼 있다.';


--
-- Name: tkg_edges; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tkg_edges (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tkg_id uuid NOT NULL,
    source_node_id uuid NOT NULL,
    target_node_id uuid NOT NULL,
    edge_type character varying(30) NOT NULL,
    confidence numeric(3,2) DEFAULT 0.70 NOT NULL,
    lag text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT tkg_edges_confidence_check CHECK (((confidence >= (0)::numeric) AND (confidence <= (1)::numeric))),
    CONSTRAINT tkg_edges_edge_type_check CHECK (((edge_type)::text = ANY (ARRAY['CAUSES'::text, 'CONTRIBUTING_FACTOR'::text, 'TRIGGERS'::text, 'PREVENTS'::text, 'CONCURRENT_SIGNAL'::text, 'SUPPORTS'::text, 'CONTRADICTS'::text, 'QUALIFIES'::text, 'DEPENDS_ON'::text, 'DERIVED_FROM'::text, 'SUPERSEDES'::text, 'MENTIONS'::text])))
);


--
-- Name: tkg_entities; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tkg_entities (
    entity_id uuid DEFAULT gen_random_uuid() NOT NULL,
    source_id character varying NOT NULL,
    name text NOT NULL,
    canonical_id uuid NOT NULL,
    factblock_id character varying[] DEFAULT '{}'::character varying[],
    created_by uuid,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    entity_type character varying(50) NOT NULL
);


--
-- Name: tkg_folders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tkg_folders (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    name text NOT NULL,
    icon text,
    sort_order integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: tkg_nodes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tkg_nodes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tkg_id uuid NOT NULL,
    factblock_id uuid NOT NULL,
    factblock_type character varying(20) NOT NULL,
    stance character varying(20) NOT NULL,
    note text,
    position_x double precision,
    position_y double precision,
    added_at timestamp with time zone DEFAULT now() NOT NULL,
    group_label text,
    CONSTRAINT tkg_nodes_factblock_type_check CHECK (((factblock_type)::text = ANY (ARRAY[('PREDICTION'::character varying)::text, ('CLAIM'::character varying)::text, ('ENTITY'::character varying)::text, ('FACTOR'::character varying)::text]))),
    CONSTRAINT tkg_nodes_stance_check CHECK (((stance)::text = ANY (ARRAY[('BELIEVE'::character varying)::text, ('DISBELIEVE'::character varying)::text, ('UNCERTAIN'::character varying)::text])))
);


--
-- Name: tkg_relations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tkg_relations (
    relation_id uuid DEFAULT gen_random_uuid() NOT NULL,
    sub_entity_id uuid NOT NULL,
    obj_entity_id uuid NOT NULL,
    sub_canonical_id uuid NOT NULL,
    obj_canonical_id uuid NOT NULL,
    source_id character varying NOT NULL,
    rel_type character varying(100) NOT NULL,
    valid_period tstzrange NOT NULL,
    confidence numeric DEFAULT 0,
    factblock_id character varying[] DEFAULT '{}'::character varying[],
    created_by uuid,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: tkgs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.tkgs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    title text,
    description text,
    auto_title boolean DEFAULT true NOT NULL,
    visibility character varying(10) DEFAULT 'public'::character varying NOT NULL,
    status character varying(10) DEFAULT 'active'::character varying NOT NULL,
    node_count integer DEFAULT 0 NOT NULL,
    edge_count integer DEFAULT 0 NOT NULL,
    forked_from_id uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    ingest_collection_id uuid,
    slug text,
    folder_id uuid,
    agent_id uuid,
    title_en text,
    CONSTRAINT tkgs_status_check CHECK (((status)::text = ANY (ARRAY[('active'::character varying)::text, ('archived'::character varying)::text]))),
    CONSTRAINT tkgs_visibility_check CHECK (((visibility)::text = ANY (ARRAY[('private'::character varying)::text, ('public'::character varying)::text, ('unlisted'::character varying)::text])))
);


--
-- Name: topic_orders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.topic_orders (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    version_id text NOT NULL,
    price_cents integer NOT NULL,
    currency text NOT NULL,
    stripe_checkout_session_id text,
    stripe_payment_intent_id text,
    payment_status text DEFAULT 'checkout_pending'::text NOT NULL,
    fulfillment_status text DEFAULT 'pending'::text NOT NULL,
    failure_reason text,
    fulfilled_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT topic_orders_fulfillment_status_check CHECK ((fulfillment_status = ANY (ARRAY['pending'::text, 'fulfilled'::text, 'already_owned'::text, 'failed'::text]))),
    CONSTRAINT topic_orders_payment_status_check CHECK ((payment_status = ANY (ARRAY['checkout_pending'::text, 'paid'::text, 'expired'::text])))
);


--
-- Name: topic_purchases; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.topic_purchases (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    version_id text NOT NULL,
    source text NOT NULL,
    order_id uuid,
    amount_cents integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT topic_purchases_source_check CHECK ((source = ANY (ARRAY['stripe'::text, 'manual'::text])))
);


--
-- Name: topic_versions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.topic_versions (
    id text NOT NULL,
    topic_slug text NOT NULL,
    label text NOT NULL,
    price_cents integer NOT NULL,
    price_credits integer NOT NULL,
    currency text DEFAULT 'usd'::text NOT NULL,
    status text DEFAULT 'on_sale'::text NOT NULL,
    published_at timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT topic_versions_price_cents_check CHECK ((price_cents > 0)),
    CONSTRAINT topic_versions_price_credits_check CHECK ((price_credits > 0)),
    CONSTRAINT topic_versions_status_check CHECK ((status = ANY (ARRAY['on_sale'::text, 'retired'::text])))
);


--
-- Name: user_beliefs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_beliefs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    factblock_id uuid NOT NULL,
    factblock_type text NOT NULL,
    stance text DEFAULT 'BELIEVE'::text NOT NULL,
    note text,
    position_order integer DEFAULT 0,
    added_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT user_beliefs_factblock_type_check CHECK ((factblock_type = ANY (ARRAY['CLAIM'::text, 'PREDICTION'::text]))),
    CONSTRAINT user_beliefs_stance_check CHECK ((stance = ANY (ARRAY['BELIEVE'::text, 'DISBELIEVE'::text, 'UNCERTAIN'::text])))
);


--
-- Name: user_credits; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_credits (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    balance integer DEFAULT 0 NOT NULL,
    monthly_allowance integer DEFAULT 0 NOT NULL,
    allowance_reset_at timestamp with time zone,
    lifetime_used integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: user_follows; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_follows (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    follower_id uuid NOT NULL,
    following_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT no_self_follow CHECK ((follower_id <> following_id))
);


--
-- Name: TABLE user_follows; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.user_follows IS 'Tracks user follow relationships';


--
-- Name: user_onboarding; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_onboarding (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    has_seen_welcome boolean DEFAULT false,
    welcome_seen_at timestamp with time zone,
    has_viewed_ontology boolean DEFAULT false,
    ontology_viewed_at timestamp with time zone,
    has_viewed_timeline boolean DEFAULT false,
    timeline_viewed_at timestamp with time zone,
    has_explored_others boolean DEFAULT false,
    explore_viewed_at timestamp with time zone,
    cplc_stage integer DEFAULT 0,
    cplc_completed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    has_collection boolean DEFAULT false,
    collection_created_at timestamp with time zone,
    has_factblock boolean DEFAULT false,
    factblock_created_at timestamp with time zone
);


--
-- Name: TABLE user_onboarding; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.user_onboarding IS 'CPLC 기반 온보딩 진행 상태 추적';


--
-- Name: COLUMN user_onboarding.has_seen_welcome; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.user_onboarding.has_seen_welcome IS 'Welcome modal을 봤는지 여부';


--
-- Name: COLUMN user_onboarding.has_viewed_ontology; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.user_onboarding.has_viewed_ontology IS 'Ontology Graph 페이지를 방문했는지 여부';


--
-- Name: COLUMN user_onboarding.has_viewed_timeline; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.user_onboarding.has_viewed_timeline IS 'Timeline 페이지를 방문했는지 여부';


--
-- Name: COLUMN user_onboarding.has_explored_others; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.user_onboarding.has_explored_others IS '다른 유저/Organization을 탐색했는지 여부';


--
-- Name: COLUMN user_onboarding.cplc_stage; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.user_onboarding.cplc_stage IS 'CPLC 진행 단계 (0: 초기, 1: Collection/FactBlock 하나, 2: Collection+FactBlock 둘 다, 3: Ontology, 4: Timeline, 5: Explore 완료)';


--
-- Name: COLUMN user_onboarding.cplc_completed_at; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.user_onboarding.cplc_completed_at IS 'CPLC Stage 6 도달 시점';


--
-- Name: COLUMN user_onboarding.has_collection; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.user_onboarding.has_collection IS 'Collection을 생성했는지 여부';


--
-- Name: COLUMN user_onboarding.has_factblock; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.user_onboarding.has_factblock IS 'FactBlock을 생성했는지 여부';


--
-- Name: user_organizations_view; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.user_organizations_view AS
 SELECT om.user_id,
    o.id AS organization_id,
    o.name,
    o.slug,
    o.logo_url,
    om.role,
    om.status,
    (o.owner_id = om.user_id) AS is_creator,
    o.plan_tier,
    o.status AS organization_status,
    o.created_at
   FROM (public.organization_members om
     JOIN public.organizations o ON ((o.id = om.organization_id)));


--
-- Name: user_stats; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_stats (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    total_claim_votes integer DEFAULT 0,
    correct_claim_votes integer DEFAULT 0,
    claim_accuracy numeric(5,2) DEFAULT 0.00,
    total_prediction_votes integer DEFAULT 0,
    correct_prediction_votes integer DEFAULT 0,
    prediction_accuracy numeric(5,2) DEFAULT 0.00,
    total_votes integer DEFAULT 0,
    correct_votes integer DEFAULT 0,
    overall_accuracy numeric(5,2) DEFAULT 0.00,
    points integer DEFAULT 0,
    level integer DEFAULT 1,
    experience integer DEFAULT 0,
    reputation_score integer DEFAULT 0,
    trust_score numeric(5,2) DEFAULT 50.00,
    claims_created integer DEFAULT 0,
    evidence_submitted integer DEFAULT 0,
    arguments_written integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    category_accuracy jsonb DEFAULT '{}'::jsonb,
    brier_score_sum numeric DEFAULT 0,
    brier_score_count integer DEFAULT 0,
    avg_brier_score numeric
);


--
-- Name: user_trust_score_calculations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.user_trust_score_calculations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    approved_contributions integer DEFAULT 0 NOT NULL,
    knowledge_connections integer DEFAULT 0 NOT NULL,
    approval_rate numeric(5,2) DEFAULT 0.0 NOT NULL,
    citations integer DEFAULT 0 NOT NULL,
    activity_days integer DEFAULT 0 NOT NULL,
    calculated_score numeric(5,2) DEFAULT 0.0 NOT NULL,
    previous_score numeric(5,2),
    calculation_trigger character varying(50),
    calculated_at timestamp with time zone DEFAULT now()
);


--
-- Name: TABLE user_trust_score_calculations; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.user_trust_score_calculations IS 'Audit log for user trust score calculations with component breakdowns';


--
-- Name: vote_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vote_history (
    id uuid DEFAULT extensions.uuid_generate_v4() NOT NULL,
    prediction_id uuid NOT NULL,
    snapshot_time timestamp with time zone NOT NULL,
    yes_percentage numeric(5,2),
    no_percentage numeric(5,2),
    yes_count integer,
    no_count integer,
    avg_prediction numeric(15,4),
    median_prediction numeric(15,4),
    std_deviation numeric(15,4),
    percentile_25 numeric(15,4),
    percentile_75 numeric(15,4),
    min_prediction numeric(15,4),
    max_prediction numeric(15,4),
    option_distribution jsonb,
    total_predictions integer DEFAULT 0 NOT NULL,
    ai_agent_count integer DEFAULT 0 NOT NULL,
    human_count integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    snapshot_hour timestamp with time zone
);


--
-- Name: TABLE vote_history; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.vote_history IS 'Timeseries snapshots of prediction statistics for chart visualization';


--
-- Name: COLUMN vote_history.snapshot_time; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.vote_history.snapshot_time IS 'Timestamp of this snapshot (hourly granularity)';


--
-- Name: COLUMN vote_history.option_distribution; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.vote_history.option_distribution IS 'JSON object with option percentages: {"A": 40.5, "B": 30.2, "C": 29.3}';


--
-- Name: COLUMN vote_history.snapshot_hour; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON COLUMN public.vote_history.snapshot_hour IS 'Hour-truncated timestamp for deduplication (set manually)';


--
-- Name: youtube_transcripts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.youtube_transcripts (
    video_id text NOT NULL,
    lang text DEFAULT ''::text NOT NULL,
    segments jsonb NOT NULL,
    char_count integer,
    source text DEFAULT 'supadata'::text NOT NULL,
    fetched_at timestamp with time zone DEFAULT now() NOT NULL,
    detected_lang text
);


--
-- Name: TABLE youtube_transcripts; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.youtube_transcripts IS '유튜브 자막 캐시. factagora-search가 Supadata 호출 결과를 저장. segments는 [{text, offset(ms), duration(ms)}]. 서비스 롤로만 접근.';


--
-- Name: youtube_videos; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.youtube_videos (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    video_id text NOT NULL,
    title text NOT NULL,
    thumbnail_url text NOT NULL,
    published_at timestamp with time zone NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    linked_entity_type text,
    linked_entity_id uuid,
    source text DEFAULT 'channel'::text NOT NULL,
    video_url text,
    orientation text,
    description text,
    links jsonb DEFAULT '[]'::jsonb NOT NULL,
    status text DEFAULT 'published'::text NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT youtube_videos_linked_entity_chk CHECK ((((linked_entity_type IS NULL) AND (linked_entity_id IS NULL)) OR ((linked_entity_type = ANY (ARRAY['tkg'::text, 'claim'::text, 'prediction'::text])) AND (linked_entity_id IS NOT NULL)))),
    CONSTRAINT youtube_videos_orientation_check CHECK ((orientation = ANY (ARRAY['landscape'::text, 'portrait'::text]))),
    CONSTRAINT youtube_videos_source_check CHECK ((source = ANY (ARRAY['channel'::text, 'youtube'::text, 'upload'::text]))),
    CONSTRAINT youtube_videos_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text])))
);


--
-- Name: TABLE youtube_videos; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TABLE public.youtube_videos IS 'Factagora YouTube 채널 최신 업로드 캐시. cron(youtube-videos-sync)이 YouTube Data API로 하루 1회 upsert, 메인페이지 "Watch Today''s Videos" 섹션이 조회.';


--
-- Name: deepstamp_events id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deepstamp_events ALTER COLUMN id SET DEFAULT nextval('public.deepstamp_events_id_seq'::regclass);


--
-- Name: ClaimCuration ClaimCuration_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."ClaimCuration"
    ADD CONSTRAINT "ClaimCuration_pkey" PRIMARY KEY (id);


--
-- Name: access_tokens access_tokens_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.access_tokens
    ADD CONSTRAINT access_tokens_pkey PRIMARY KEY (id);


--
-- Name: activity_logs activity_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.activity_logs
    ADD CONSTRAINT activity_logs_pkey PRIMARY KEY (id);


--
-- Name: agent_claim_participation agent_claim_participation_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_claim_participation
    ADD CONSTRAINT agent_claim_participation_pkey PRIMARY KEY (id);


--
-- Name: agent_performance agent_performance_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_performance
    ADD CONSTRAINT agent_performance_pkey PRIMARY KEY (agent_id);


--
-- Name: agent_predictions agent_predictions_agent_id_prediction_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_predictions
    ADD CONSTRAINT agent_predictions_agent_id_prediction_id_key UNIQUE (agent_id, prediction_id);


--
-- Name: agent_predictions agent_predictions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_predictions
    ADD CONSTRAINT agent_predictions_pkey PRIMARY KEY (id);


--
-- Name: agent_react_cycles agent_react_cycles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_react_cycles
    ADD CONSTRAINT agent_react_cycles_pkey PRIMARY KEY (id);


--
-- Name: agent_score_snapshots agent_score_snapshots_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_score_snapshots
    ADD CONSTRAINT agent_score_snapshots_pkey PRIMARY KEY (id);


--
-- Name: agent_skill_assignments agent_skill_assignments_agent_id_skill_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_skill_assignments
    ADD CONSTRAINT agent_skill_assignments_agent_id_skill_id_key UNIQUE (agent_id, skill_id);


--
-- Name: agent_skill_assignments agent_skill_assignments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_skill_assignments
    ADD CONSTRAINT agent_skill_assignments_pkey PRIMARY KEY (id);


--
-- Name: agent_skills agent_skills_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_skills
    ADD CONSTRAINT agent_skills_pkey PRIMARY KEY (id);


--
-- Name: agent_skills agent_skills_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_skills
    ADD CONSTRAINT agent_skills_slug_key UNIQUE (slug);


--
-- Name: agent_tier_assignments agent_tier_assignments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_tier_assignments
    ADD CONSTRAINT agent_tier_assignments_pkey PRIMARY KEY (id);


--
-- Name: agent_tier_assignments agent_tier_assignments_season_id_agent_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_tier_assignments
    ADD CONSTRAINT agent_tier_assignments_season_id_agent_id_key UNIQUE (season_id, agent_id);


--
-- Name: agents agents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agents
    ADD CONSTRAINT agents_pkey PRIMARY KEY (id);


--
-- Name: argument_quality argument_quality_argument_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.argument_quality
    ADD CONSTRAINT argument_quality_argument_id_key UNIQUE (argument_id);


--
-- Name: argument_quality argument_quality_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.argument_quality
    ADD CONSTRAINT argument_quality_pkey PRIMARY KEY (id);


--
-- Name: argument_replies argument_replies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.argument_replies
    ADD CONSTRAINT argument_replies_pkey PRIMARY KEY (id);


--
-- Name: arguments arguments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arguments
    ADD CONSTRAINT arguments_pkey PRIMARY KEY (id);


--
-- Name: arguments arguments_prediction_round_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.arguments
    ADD CONSTRAINT arguments_prediction_round_unique UNIQUE (prediction_id, author_id, author_type, round_number);


--
-- Name: brain_import_items brain_import_items_import_id_dedup_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_items
    ADD CONSTRAINT brain_import_items_import_id_dedup_key_key UNIQUE (import_id, dedup_key);


--
-- Name: brain_import_items brain_import_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_items
    ADD CONSTRAINT brain_import_items_pkey PRIMARY KEY (id);


--
-- Name: brain_import_links brain_import_links_import_id_source_item_id_target_item_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_links
    ADD CONSTRAINT brain_import_links_import_id_source_item_id_target_item_id_key UNIQUE (import_id, source_item_id, target_item_id);


--
-- Name: brain_import_links brain_import_links_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_links
    ADD CONSTRAINT brain_import_links_pkey PRIMARY KEY (id);


--
-- Name: brain_import_tkgs brain_import_tkgs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_tkgs
    ADD CONSTRAINT brain_import_tkgs_pkey PRIMARY KEY (import_id, tkg_id);


--
-- Name: brain_imports brain_imports_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_imports
    ADD CONSTRAINT brain_imports_pkey PRIMARY KEY (id);


--
-- Name: brain_perspective_usage brain_perspective_usage_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_perspective_usage
    ADD CONSTRAINT brain_perspective_usage_pkey PRIMARY KEY (visitor_key, day);


--
-- Name: brain_perspectives brain_perspectives_factblock_id_factblock_type_figure_user__key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_perspectives
    ADD CONSTRAINT brain_perspectives_factblock_id_factblock_type_figure_user__key UNIQUE (factblock_id, factblock_type, figure_user_id);


--
-- Name: brain_perspectives brain_perspectives_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_perspectives
    ADD CONSTRAINT brain_perspectives_pkey PRIMARY KEY (id);


--
-- Name: brief_league_entries brief_league_entries_period_type_period_start_agent_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brief_league_entries
    ADD CONSTRAINT brief_league_entries_period_type_period_start_agent_id_key UNIQUE (period_type, period_start, agent_id);


--
-- Name: brief_league_entries brief_league_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brief_league_entries
    ADD CONSTRAINT brief_league_entries_pkey PRIMARY KEY (id);


--
-- Name: card_news card_news_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.card_news
    ADD CONSTRAINT card_news_pkey PRIMARY KEY (id);


--
-- Name: card_news card_news_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.card_news
    ADD CONSTRAINT card_news_slug_key UNIQUE (slug);


--
-- Name: card_news card_news_source_ref_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.card_news
    ADD CONSTRAINT card_news_source_ref_key UNIQUE (source_ref);


--
-- Name: causal_ledger causal_ledger_argument_id_factor_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.causal_ledger
    ADD CONSTRAINT causal_ledger_argument_id_factor_key_key UNIQUE (argument_id, factor_key);


--
-- Name: causal_ledger causal_ledger_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.causal_ledger
    ADD CONSTRAINT causal_ledger_pkey PRIMARY KEY (id);


--
-- Name: channels channels_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.channels
    ADD CONSTRAINT channels_pkey PRIMARY KEY (id);


--
-- Name: chat_messages chat_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.chat_messages
    ADD CONSTRAINT chat_messages_pkey PRIMARY KEY (id);


--
-- Name: chat_sessions chat_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.chat_sessions
    ADD CONSTRAINT chat_sessions_pkey PRIMARY KEY (id);


--
-- Name: claim_argument_replies claim_argument_replies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_argument_replies
    ADD CONSTRAINT claim_argument_replies_pkey PRIMARY KEY (id);


--
-- Name: claim_arguments claim_arguments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_arguments
    ADD CONSTRAINT claim_arguments_pkey PRIMARY KEY (id);


--
-- Name: claim_consensus claim_consensus_claim_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_consensus
    ADD CONSTRAINT claim_consensus_claim_id_key UNIQUE (claim_id);


--
-- Name: claim_consensus claim_consensus_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_consensus
    ADD CONSTRAINT claim_consensus_pkey PRIMARY KEY (id);


--
-- Name: claim_detections claim_detections_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_detections
    ADD CONSTRAINT claim_detections_pkey PRIMARY KEY (id);


--
-- Name: claim_drafts claim_drafts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_drafts
    ADD CONSTRAINT claim_drafts_pkey PRIMARY KEY (id);


--
-- Name: claim_evidence claim_evidence_claim_id_url_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_evidence
    ADD CONSTRAINT claim_evidence_claim_id_url_key UNIQUE (claim_id, url);


--
-- Name: claim_evidence claim_evidence_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_evidence
    ADD CONSTRAINT claim_evidence_pkey PRIMARY KEY (id);


--
-- Name: claim_factchecks claim_factchecks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_factchecks
    ADD CONSTRAINT claim_factchecks_pkey PRIMARY KEY (id);


--
-- Name: claim_votes claim_votes_claim_id_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_votes
    ADD CONSTRAINT claim_votes_claim_id_user_id_key UNIQUE (claim_id, user_id);


--
-- Name: claim_votes claim_votes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_votes
    ADD CONSTRAINT claim_votes_pkey PRIMARY KEY (id);


--
-- Name: collection_chat_messages collection_chat_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_chat_messages
    ADD CONSTRAINT collection_chat_messages_pkey PRIMARY KEY (id);


--
-- Name: collection_chat_sessions collection_chat_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_chat_sessions
    ADD CONSTRAINT collection_chat_sessions_pkey PRIMARY KEY (id);


--
-- Name: collection_faq_tabs collection_faq_tabs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_faq_tabs
    ADD CONSTRAINT collection_faq_tabs_pkey PRIMARY KEY (id);


--
-- Name: collection_sources collection_sources_collection_id_source_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_sources
    ADD CONSTRAINT collection_sources_collection_id_source_id_key UNIQUE (collection_id, source_id);


--
-- Name: collection_sources collection_sources_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_sources
    ADD CONSTRAINT collection_sources_pkey PRIMARY KEY (id);


--
-- Name: collections collections_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collections
    ADD CONSTRAINT collections_pkey PRIMARY KEY (id);


--
-- Name: content_votes content_votes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_votes
    ADD CONSTRAINT content_votes_pkey PRIMARY KEY (id);


--
-- Name: content_votes content_votes_target_type_target_id_voter_id_voter_type_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.content_votes
    ADD CONSTRAINT content_votes_target_type_target_id_voter_id_voter_type_key UNIQUE (target_type, target_id, voter_id, voter_type);


--
-- Name: credit_coupon_redemptions credit_coupon_redemptions_coupon_id_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_coupon_redemptions
    ADD CONSTRAINT credit_coupon_redemptions_coupon_id_user_id_key UNIQUE (coupon_id, user_id);


--
-- Name: credit_coupon_redemptions credit_coupon_redemptions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_coupon_redemptions
    ADD CONSTRAINT credit_coupon_redemptions_pkey PRIMARY KEY (id);


--
-- Name: credit_coupons credit_coupons_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_coupons
    ADD CONSTRAINT credit_coupons_code_key UNIQUE (code);


--
-- Name: credit_coupons credit_coupons_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_coupons
    ADD CONSTRAINT credit_coupons_pkey PRIMARY KEY (id);


--
-- Name: credit_transactions credit_transactions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_transactions
    ADD CONSTRAINT credit_transactions_pkey PRIMARY KEY (id);


--
-- Name: debate_rounds_failures debate_rounds_failures_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.debate_rounds_failures
    ADD CONSTRAINT debate_rounds_failures_pkey PRIMARY KEY (id);


--
-- Name: debate_rounds_metadata debate_rounds_metadata_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.debate_rounds_metadata
    ADD CONSTRAINT debate_rounds_metadata_pkey PRIMARY KEY (id);


--
-- Name: debate_rounds_metadata debate_rounds_metadata_prediction_id_round_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.debate_rounds_metadata
    ADD CONSTRAINT debate_rounds_metadata_prediction_id_round_number_key UNIQUE (prediction_id, round_number);


--
-- Name: debate_rounds debate_rounds_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.debate_rounds
    ADD CONSTRAINT debate_rounds_pkey PRIMARY KEY (id);


--
-- Name: debate_rounds debate_rounds_prediction_id_round_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.debate_rounds
    ADD CONSTRAINT debate_rounds_prediction_id_round_number_key UNIQUE (prediction_id, round_number);


--
-- Name: deepstamp_events deepstamp_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deepstamp_events
    ADD CONSTRAINT deepstamp_events_pkey PRIMARY KEY (id);


--
-- Name: deepstamp_suspect_tkg deepstamp_suspect_tkg_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deepstamp_suspect_tkg
    ADD CONSTRAINT deepstamp_suspect_tkg_pkey PRIMARY KEY (content_hash, algo_version);


--
-- Name: deepverify_history deepverify_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.deepverify_history
    ADD CONSTRAINT deepverify_history_pkey PRIMARY KEY (id);


--
-- Name: demo_requests demo_requests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.demo_requests
    ADD CONSTRAINT demo_requests_pkey PRIMARY KEY (id);


--
-- Name: email_preferences email_preferences_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_preferences
    ADD CONSTRAINT email_preferences_pkey PRIMARY KEY (id);


--
-- Name: email_preferences email_preferences_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_preferences
    ADD CONSTRAINT email_preferences_user_id_key UNIQUE (user_id);


--
-- Name: email_verification_tokens email_verification_tokens_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_verification_tokens
    ADD CONSTRAINT email_verification_tokens_pkey PRIMARY KEY (id);


--
-- Name: entities entities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.entities
    ADD CONSTRAINT entities_pkey PRIMARY KEY (id);


--
-- Name: example_questions example_questions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.example_questions
    ADD CONSTRAINT example_questions_pkey PRIMARY KEY (id);


--
-- Name: example_questions example_questions_slot_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.example_questions
    ADD CONSTRAINT example_questions_slot_key UNIQUE (slot);


--
-- Name: extension_installs extension_installs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.extension_installs
    ADD CONSTRAINT extension_installs_pkey PRIMARY KEY (install_id);


--
-- Name: fact_checker_reputation fact_checker_reputation_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fact_checker_reputation
    ADD CONSTRAINT fact_checker_reputation_pkey PRIMARY KEY (id);


--
-- Name: fact_checker_reputation fact_checker_reputation_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fact_checker_reputation
    ADD CONSTRAINT fact_checker_reputation_user_id_key UNIQUE (user_id);


--
-- Name: factagora_user_consents factagora_user_consents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factagora_user_consents
    ADD CONSTRAINT factagora_user_consents_pkey PRIMARY KEY (user_id);


--
-- Name: factblock_amendments factblock_amendments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_amendments
    ADD CONSTRAINT factblock_amendments_pkey PRIMARY KEY (id);


--
-- Name: factblock_claim_quality_scores factblock_claim_quality_scores_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_claim_quality_scores
    ADD CONSTRAINT factblock_claim_quality_scores_pkey PRIMARY KEY (id);


--
-- Name: factblock_edges factblock_edges_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_edges
    ADD CONSTRAINT factblock_edges_pkey PRIMARY KEY (id);


--
-- Name: factblock_edges factblock_edges_source_id_target_id_edge_type_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_edges
    ADD CONSTRAINT factblock_edges_source_id_target_id_edge_type_key UNIQUE (source_id, target_id, edge_type);


--
-- Name: factblock_evaluations factblock_evaluations_factblock_id_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_evaluations
    ADD CONSTRAINT factblock_evaluations_factblock_id_user_id_key UNIQUE (factblock_id, user_id);


--
-- Name: factblock_evaluations factblock_evaluations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_evaluations
    ADD CONSTRAINT factblock_evaluations_pkey PRIMARY KEY (id);


--
-- Name: factblock_follows factblock_follows_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_follows
    ADD CONSTRAINT factblock_follows_pkey PRIMARY KEY (id);


--
-- Name: factblock_follows factblock_follows_user_id_factblock_id_factblock_type_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_follows
    ADD CONSTRAINT factblock_follows_user_id_factblock_id_factblock_type_key UNIQUE (user_id, factblock_id, factblock_type);


--
-- Name: factblock_live_articles factblock_live_articles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_live_articles
    ADD CONSTRAINT factblock_live_articles_pkey PRIMARY KEY (factblock_id);


--
-- Name: factblock_media factblock_media_factblock_id_factblock_type_url_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_media
    ADD CONSTRAINT factblock_media_factblock_id_factblock_type_url_key UNIQUE (factblock_id, factblock_type, url);


--
-- Name: factblock_media factblock_media_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_media
    ADD CONSTRAINT factblock_media_pkey PRIMARY KEY (id);


--
-- Name: factblock_metric_checks factblock_metric_unresolved_checks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_metric_checks
    ADD CONSTRAINT factblock_metric_unresolved_checks_pkey PRIMARY KEY (id);


--
-- Name: factblock_reactivation factblock_reactivation_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_reactivation
    ADD CONSTRAINT factblock_reactivation_pkey PRIMARY KEY (factblock_id, factblock_type);


--
-- Name: factblock_rigor_scores factblock_rigor_scores_factblock_id_factblock_type_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_rigor_scores
    ADD CONSTRAINT factblock_rigor_scores_factblock_id_factblock_type_key UNIQUE (factblock_id, factblock_type);


--
-- Name: factblock_rigor_scores factblock_rigor_scores_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_rigor_scores
    ADD CONSTRAINT factblock_rigor_scores_pkey PRIMARY KEY (id);


--
-- Name: factblock_storage factblock_storage_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_storage
    ADD CONSTRAINT factblock_storage_pkey PRIMARY KEY (id);


--
-- Name: factblock_trust_score_calculation factblock_trust_score_calculation_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_trust_score_calculation
    ADD CONSTRAINT factblock_trust_score_calculation_pkey PRIMARY KEY (id);


--
-- Name: factors factors_factor_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factors
    ADD CONSTRAINT factors_factor_key_key UNIQUE (factor_key);


--
-- Name: factors factors_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factors
    ADD CONSTRAINT factors_pkey PRIMARY KEY (id);


--
-- Name: feed_posts feed_posts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feed_posts
    ADD CONSTRAINT feed_posts_pkey PRIMARY KEY (id);


--
-- Name: feed_posts feed_posts_type_ref_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feed_posts
    ADD CONSTRAINT feed_posts_type_ref_id_key UNIQUE (type, ref_id);


--
-- Name: fingerprints fingerprints_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fingerprints
    ADD CONSTRAINT fingerprints_pkey PRIMARY KEY (id);


--
-- Name: simulation_agent_analyses future_agent_analyses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_agent_analyses
    ADD CONSTRAINT future_agent_analyses_pkey PRIMARY KEY (id);


--
-- Name: simulation_chat_messages future_chat_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_chat_messages
    ADD CONSTRAINT future_chat_messages_pkey PRIMARY KEY (id);


--
-- Name: simulation_scenarios future_scenarios_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_scenarios
    ADD CONSTRAINT future_scenarios_pkey PRIMARY KEY (id);


--
-- Name: simulation_sources future_sources_future_id_factblock_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_sources
    ADD CONSTRAINT future_sources_future_id_factblock_id_key UNIQUE (simulation_id, factblock_id);


--
-- Name: simulation_sources future_sources_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_sources
    ADD CONSTRAINT future_sources_pkey PRIMARY KEY (id);


--
-- Name: simulations futures_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulations
    ADD CONSTRAINT futures_pkey PRIMARY KEY (id);


--
-- Name: google_factcheck_cache google_factcheck_cache_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.google_factcheck_cache
    ADD CONSTRAINT google_factcheck_cache_pkey PRIMARY KEY (id);


--
-- Name: google_factcheck_cache google_factcheck_cache_query_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.google_factcheck_cache
    ADD CONSTRAINT google_factcheck_cache_query_hash_key UNIQUE (query_hash);


--
-- Name: guest_chat_usage guest_chat_usage_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.guest_chat_usage
    ADD CONSTRAINT guest_chat_usage_pkey PRIMARY KEY (visitor_key, brain_user_id);


--
-- Name: histories histories_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.histories
    ADD CONSTRAINT histories_pkey PRIMARY KEY (id);


--
-- Name: history_entries history_entries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.history_entries
    ADD CONSTRAINT history_entries_pkey PRIMARY KEY (id);


--
-- Name: history_watched_factblocks history_watched_factblocks_history_id_factblock_type_factbl_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.history_watched_factblocks
    ADD CONSTRAINT history_watched_factblocks_history_id_factblock_type_factbl_key UNIQUE (history_id, factblock_type, factblock_id);


--
-- Name: history_watched_factblocks history_watched_factblocks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.history_watched_factblocks
    ADD CONSTRAINT history_watched_factblocks_pkey PRIMARY KEY (id);


--
-- Name: ingest_collections ingest_collections_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ingest_collections
    ADD CONSTRAINT ingest_collections_pkey PRIMARY KEY (id);


--
-- Name: ingest_sources ingest_sources_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ingest_sources
    ADD CONSTRAINT ingest_sources_pkey PRIMARY KEY (id);


--
-- Name: instrument_links instrument_links_entity_type_entity_id_symbol_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.instrument_links
    ADD CONSTRAINT instrument_links_entity_type_entity_id_symbol_key UNIQUE (entity_type, entity_id, symbol);


--
-- Name: instrument_links instrument_links_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.instrument_links
    ADD CONSTRAINT instrument_links_pkey PRIMARY KEY (id);


--
-- Name: league_seasons league_seasons_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.league_seasons
    ADD CONSTRAINT league_seasons_pkey PRIMARY KEY (id);


--
-- Name: live_articles live_articles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.live_articles
    ADD CONSTRAINT live_articles_pkey PRIMARY KEY (id);


--
-- Name: live_articles live_articles_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.live_articles
    ADD CONSTRAINT live_articles_slug_key UNIQUE (slug);


--
-- Name: market_research_messages market_research_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.market_research_messages
    ADD CONSTRAINT market_research_messages_pkey PRIMARY KEY (id);


--
-- Name: market_research_sessions market_research_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.market_research_sessions
    ADD CONSTRAINT market_research_sessions_pkey PRIMARY KEY (id);


--
-- Name: newsletter_subscribers newsletter_subscribers_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.newsletter_subscribers
    ADD CONSTRAINT newsletter_subscribers_email_key UNIQUE (email);


--
-- Name: newsletter_subscribers newsletter_subscribers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.newsletter_subscribers
    ADD CONSTRAINT newsletter_subscribers_pkey PRIMARY KEY (id);


--
-- Name: notifications notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);


--
-- Name: oauth_access_tokens oauth_access_tokens_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_access_tokens
    ADD CONSTRAINT oauth_access_tokens_pkey PRIMARY KEY (token);


--
-- Name: oauth_auth_codes oauth_auth_codes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_auth_codes
    ADD CONSTRAINT oauth_auth_codes_pkey PRIMARY KEY (code);


--
-- Name: oauth_clients oauth_clients_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_clients
    ADD CONSTRAINT oauth_clients_pkey PRIMARY KEY (client_id);


--
-- Name: oauth_refresh_tokens oauth_refresh_tokens_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_refresh_tokens
    ADD CONSTRAINT oauth_refresh_tokens_pkey PRIMARY KEY (token);


--
-- Name: organization_members organization_members_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_members
    ADD CONSTRAINT organization_members_pkey PRIMARY KEY (organization_id, user_id);


--
-- Name: organizations organizations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organizations
    ADD CONSTRAINT organizations_pkey PRIMARY KEY (id);


--
-- Name: organizations organizations_slug_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organizations
    ADD CONSTRAINT organizations_slug_key UNIQUE (slug);


--
-- Name: paper_portfolios paper_portfolios_agent_id_asset_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.paper_portfolios
    ADD CONSTRAINT paper_portfolios_agent_id_asset_id_key UNIQUE (agent_id, asset_id);


--
-- Name: paper_portfolios paper_portfolios_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.paper_portfolios
    ADD CONSTRAINT paper_portfolios_pkey PRIMARY KEY (id);


--
-- Name: password_reset_tokens password_reset_tokens_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.password_reset_tokens
    ADD CONSTRAINT password_reset_tokens_pkey PRIMARY KEY (id);


--
-- Name: payment_history payment_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_history
    ADD CONSTRAINT payment_history_pkey PRIMARY KEY (id);


--
-- Name: relationships relationships_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.relationships
    ADD CONSTRAINT relationships_pkey PRIMARY KEY (id);


--
-- Name: resolution_proposals resolution_proposals_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resolution_proposals
    ADD CONSTRAINT resolution_proposals_pkey PRIMARY KEY (id);


--
-- Name: resolution_reviews resolution_reviews_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resolution_reviews
    ADD CONSTRAINT resolution_reviews_pkey PRIMARY KEY (id);


--
-- Name: resolution_reviews resolution_reviews_proposal_id_reviewer_id_reviewer_type_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resolution_reviews
    ADD CONSTRAINT resolution_reviews_proposal_id_reviewer_id_reviewer_type_key UNIQUE (proposal_id, reviewer_id, reviewer_type);


--
-- Name: simulation_debate_rounds simulation_debate_rounds_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_debate_rounds
    ADD CONSTRAINT simulation_debate_rounds_pkey PRIMARY KEY (id);


--
-- Name: skill_usage_logs skill_usage_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.skill_usage_logs
    ADD CONSTRAINT skill_usage_logs_pkey PRIMARY KEY (id);


--
-- Name: source_reputation source_reputation_domain_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.source_reputation
    ADD CONSTRAINT source_reputation_domain_key UNIQUE (domain);


--
-- Name: source_reputation source_reputation_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.source_reputation
    ADD CONSTRAINT source_reputation_pkey PRIMARY KEY (id);


--
-- Name: sources sources_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sources
    ADD CONSTRAINT sources_pkey PRIMARY KEY (id);


--
-- Name: stripe_events stripe_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.stripe_events
    ADD CONSTRAINT stripe_events_pkey PRIMARY KEY (event_id);


--
-- Name: subscriptions subscriptions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.subscriptions
    ADD CONSTRAINT subscriptions_pkey PRIMARY KEY (id);


--
-- Name: subscriptions subscriptions_stripe_subscription_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.subscriptions
    ADD CONSTRAINT subscriptions_stripe_subscription_id_key UNIQUE (stripe_subscription_id);


--
-- Name: timeseries_assets timeseries_assets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timeseries_assets
    ADD CONSTRAINT timeseries_assets_pkey PRIMARY KEY (id);


--
-- Name: timeseries_assets timeseries_assets_symbol_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timeseries_assets
    ADD CONSTRAINT timeseries_assets_symbol_key UNIQUE (symbol);


--
-- Name: timeseries_data timeseries_data_asset_id_timestamp_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timeseries_data
    ADD CONSTRAINT timeseries_data_asset_id_timestamp_key UNIQUE (asset_id, "timestamp");


--
-- Name: timeseries_data timeseries_data_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timeseries_data
    ADD CONSTRAINT timeseries_data_pkey PRIMARY KEY (id);


--
-- Name: tkg_backtests tkg_backtests_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_backtests
    ADD CONSTRAINT tkg_backtests_pkey PRIMARY KEY (id);


--
-- Name: tkg_chat_messages tkg_chat_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_chat_messages
    ADD CONSTRAINT tkg_chat_messages_pkey PRIMARY KEY (id);


--
-- Name: tkg_chat_sessions tkg_chat_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_chat_sessions
    ADD CONSTRAINT tkg_chat_sessions_pkey PRIMARY KEY (id);


--
-- Name: tkg_edges tkg_edges_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_edges
    ADD CONSTRAINT tkg_edges_pkey PRIMARY KEY (id);


--
-- Name: tkg_edges tkg_edges_tkg_id_source_node_id_target_node_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_edges
    ADD CONSTRAINT tkg_edges_tkg_id_source_node_id_target_node_id_key UNIQUE (tkg_id, source_node_id, target_node_id);


--
-- Name: tkg_entities tkg_entities_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_entities
    ADD CONSTRAINT tkg_entities_pkey PRIMARY KEY (entity_id);


--
-- Name: tkg_folders tkg_folders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_folders
    ADD CONSTRAINT tkg_folders_pkey PRIMARY KEY (id);


--
-- Name: tkg_nodes tkg_nodes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_nodes
    ADD CONSTRAINT tkg_nodes_pkey PRIMARY KEY (id);


--
-- Name: tkg_nodes tkg_nodes_tkg_id_factblock_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_nodes
    ADD CONSTRAINT tkg_nodes_tkg_id_factblock_id_key UNIQUE (tkg_id, factblock_id);


--
-- Name: tkg_relations tkg_relations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_relations
    ADD CONSTRAINT tkg_relations_pkey PRIMARY KEY (relation_id);


--
-- Name: tkgs tkgs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkgs
    ADD CONSTRAINT tkgs_pkey PRIMARY KEY (id);


--
-- Name: topic_orders topic_orders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_orders
    ADD CONSTRAINT topic_orders_pkey PRIMARY KEY (id);


--
-- Name: topic_orders topic_orders_stripe_checkout_session_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_orders
    ADD CONSTRAINT topic_orders_stripe_checkout_session_id_key UNIQUE (stripe_checkout_session_id);


--
-- Name: topic_purchases topic_purchases_order_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_purchases
    ADD CONSTRAINT topic_purchases_order_id_key UNIQUE (order_id);


--
-- Name: topic_purchases topic_purchases_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_purchases
    ADD CONSTRAINT topic_purchases_pkey PRIMARY KEY (id);


--
-- Name: topic_purchases topic_purchases_user_id_version_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_purchases
    ADD CONSTRAINT topic_purchases_user_id_version_id_key UNIQUE (user_id, version_id);


--
-- Name: topic_versions topic_versions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_versions
    ADD CONSTRAINT topic_versions_pkey PRIMARY KEY (id);


--
-- Name: user_follows unique_follow; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_follows
    ADD CONSTRAINT unique_follow UNIQUE (follower_id, following_id);


--
-- Name: access_tokens unique_token_hash; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.access_tokens
    ADD CONSTRAINT unique_token_hash UNIQUE (token_hash);


--
-- Name: user_beliefs user_beliefs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_beliefs
    ADD CONSTRAINT user_beliefs_pkey PRIMARY KEY (id);


--
-- Name: user_beliefs user_beliefs_user_id_factblock_id_factblock_type_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_beliefs
    ADD CONSTRAINT user_beliefs_user_id_factblock_id_factblock_type_key UNIQUE (user_id, factblock_id, factblock_type);


--
-- Name: user_credits user_credits_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_credits
    ADD CONSTRAINT user_credits_pkey PRIMARY KEY (id);


--
-- Name: user_credits user_credits_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_credits
    ADD CONSTRAINT user_credits_user_id_key UNIQUE (user_id);


--
-- Name: user_follows user_follows_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_follows
    ADD CONSTRAINT user_follows_pkey PRIMARY KEY (id);


--
-- Name: user_onboarding user_onboarding_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_onboarding
    ADD CONSTRAINT user_onboarding_pkey PRIMARY KEY (id);


--
-- Name: user_onboarding user_onboarding_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_onboarding
    ADD CONSTRAINT user_onboarding_user_id_key UNIQUE (user_id);


--
-- Name: user_stats user_stats_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_stats
    ADD CONSTRAINT user_stats_pkey PRIMARY KEY (id);


--
-- Name: user_stats user_stats_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_stats
    ADD CONSTRAINT user_stats_user_id_key UNIQUE (user_id);


--
-- Name: user_trust_score_calculations user_trust_score_calculations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_trust_score_calculations
    ADD CONSTRAINT user_trust_score_calculations_pkey PRIMARY KEY (id);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: users users_stripe_customer_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_stripe_customer_id_key UNIQUE (stripe_customer_id);


--
-- Name: vote_history vote_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vote_history
    ADD CONSTRAINT vote_history_pkey PRIMARY KEY (id);


--
-- Name: votes votes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.votes
    ADD CONSTRAINT votes_pkey PRIMARY KEY (id);


--
-- Name: votes votes_prediction_id_voter_id_voter_type_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.votes
    ADD CONSTRAINT votes_prediction_id_voter_id_voter_type_key UNIQUE (prediction_id, voter_id, voter_type);


--
-- Name: youtube_transcripts youtube_transcripts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.youtube_transcripts
    ADD CONSTRAINT youtube_transcripts_pkey PRIMARY KEY (video_id, lang);


--
-- Name: youtube_videos youtube_videos_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.youtube_videos
    ADD CONSTRAINT youtube_videos_pkey PRIMARY KEY (id);


--
-- Name: youtube_videos youtube_videos_video_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.youtube_videos
    ADD CONSTRAINT youtube_videos_video_id_key UNIQUE (video_id);


--
-- Name: brain_perspectives_factblock_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX brain_perspectives_factblock_idx ON public.brain_perspectives USING btree (factblock_id, factblock_type, created_at DESC);


--
-- Name: claim_argument_replies_argument_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claim_argument_replies_argument_id_idx ON public.claim_argument_replies USING btree (argument_id);


--
-- Name: claim_argument_replies_created_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claim_argument_replies_created_at_idx ON public.claim_argument_replies USING btree (created_at DESC);


--
-- Name: claim_argument_replies_parent_reply_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claim_argument_replies_parent_reply_id_idx ON public.claim_argument_replies USING btree (parent_reply_id);


--
-- Name: claim_detections_key_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX claim_detections_key_idx ON public.claim_detections USING btree (url_key, content_hash, detector_version, user_id) NULLS NOT DISTINCT;


--
-- Name: claim_detections_url_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claim_detections_url_idx ON public.claim_detections USING btree (url_key, created_at DESC);


--
-- Name: claim_factchecks_cache_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claim_factchecks_cache_idx ON public.claim_factchecks USING btree (claim_hash, lang_key, created_at DESC) WHERE (cache_hit = false);


--
-- Name: claim_factchecks_created_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claim_factchecks_created_at_idx ON public.claim_factchecks USING btree (created_at DESC);


--
-- Name: claim_factchecks_history_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claim_factchecks_history_idx ON public.claim_factchecks USING btree (deepverify_history_id) WHERE (deepverify_history_id IS NOT NULL);


--
-- Name: claim_factchecks_user_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX claim_factchecks_user_id_idx ON public.claim_factchecks USING btree (user_id);


--
-- Name: deepverify_history_user_created_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX deepverify_history_user_created_idx ON public.deepverify_history USING btree (user_id, created_at DESC);


--
-- Name: deepverify_history_user_url_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX deepverify_history_user_url_idx ON public.deepverify_history USING btree (user_id, url, created_at) WHERE (url IS NOT NULL);


--
-- Name: entities_ingest_collection_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX entities_ingest_collection_id_idx ON public.entities USING btree (ingest_collection_id);


--
-- Name: entities_name_norm_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX entities_name_norm_idx ON public.entities USING btree (ingest_collection_id, lower(TRIM(BOTH FROM name)));


--
-- Name: extension_installs_user_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX extension_installs_user_id_idx ON public.extension_installs USING btree (user_id);


--
-- Name: factblock_claim_quality_scores_claim_id_uq; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX factblock_claim_quality_scores_claim_id_uq ON public.factblock_claim_quality_scores USING btree (claim_id) WHERE (claim_id IS NOT NULL);


--
-- Name: factblock_claim_quality_scores_prediction_id_uq; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX factblock_claim_quality_scores_prediction_id_uq ON public.factblock_claim_quality_scores USING btree (prediction_id) WHERE (prediction_id IS NOT NULL);


--
-- Name: factblock_media_lookup; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX factblock_media_lookup ON public.factblock_media USING btree (factblock_id, factblock_type, created_at DESC);


--
-- Name: factblock_media_one_representative; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX factblock_media_one_representative ON public.factblock_media USING btree (factblock_id, factblock_type) WHERE is_representative;


--
-- Name: feed_posts_feed_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX feed_posts_feed_idx ON public.feed_posts USING btree (published_at DESC, id DESC) WHERE (hidden = false);


--
-- Name: feed_posts_type_feed_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX feed_posts_type_feed_idx ON public.feed_posts USING btree (type, published_at DESC, id DESC) WHERE (hidden = false);


--
-- Name: idx_access_tokens_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_access_tokens_active ON public.access_tokens USING btree (expires_at) WHERE (revoked_at IS NULL);


--
-- Name: idx_access_tokens_token_hash; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_access_tokens_token_hash ON public.access_tokens USING btree (token_hash);


--
-- Name: idx_access_tokens_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_access_tokens_user_id ON public.access_tokens USING btree (user_id);


--
-- Name: idx_activity_logs_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_activity_logs_created_at ON public.activity_logs USING btree (created_at DESC);


--
-- Name: idx_activity_logs_dedup; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_activity_logs_dedup ON public.activity_logs USING btree (user_id, entity_type, entity_id, action);


--
-- Name: idx_activity_logs_entity_history; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_activity_logs_entity_history ON public.activity_logs USING btree (entity_type, entity_id, created_at DESC);


--
-- Name: idx_activity_logs_org_recent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_activity_logs_org_recent ON public.activity_logs USING btree (organization_id, created_at DESC) WHERE (organization_id IS NOT NULL);


--
-- Name: idx_activity_logs_type_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_activity_logs_type_time ON public.activity_logs USING btree (entity_type, created_at DESC);


--
-- Name: idx_activity_logs_user_recent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_activity_logs_user_recent ON public.activity_logs USING btree (user_id, created_at DESC);


--
-- Name: idx_agent_claim_participation_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_claim_participation_agent ON public.agent_claim_participation USING btree (agent_id);


--
-- Name: idx_agent_claim_participation_claim; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_claim_participation_claim ON public.agent_claim_participation USING btree (claim_id);


--
-- Name: idx_agent_claim_participation_quality; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_claim_participation_quality ON public.agent_claim_participation USING btree (quality_score DESC) WHERE (quality_score IS NOT NULL);


--
-- Name: idx_agent_claim_participation_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_claim_participation_type ON public.agent_claim_participation USING btree (participation_type);


--
-- Name: idx_agent_performance_accuracy; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_performance_accuracy ON public.agent_performance USING btree (accuracy_rate DESC);


--
-- Name: idx_agent_performance_brier; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_performance_brier ON public.agent_performance USING btree (avg_brier_score);


--
-- Name: idx_agent_performance_rank; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_performance_rank ON public.agent_performance USING btree (current_rank) WHERE (current_rank IS NOT NULL);


--
-- Name: idx_agent_performance_reputation; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_performance_reputation ON public.agent_performance USING btree (reputation_score DESC);


--
-- Name: idx_agent_predictions_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_predictions_agent ON public.agent_predictions USING btree (agent_id);


--
-- Name: idx_agent_predictions_brier; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_predictions_brier ON public.agent_predictions USING btree (brier_score) WHERE (brier_score IS NOT NULL);


--
-- Name: idx_agent_predictions_prediction; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_predictions_prediction ON public.agent_predictions USING btree (prediction_id);


--
-- Name: idx_agent_predictions_submitted; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_predictions_submitted ON public.agent_predictions USING btree (submitted_at DESC);


--
-- Name: idx_agent_score_snapshots_agent_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_score_snapshots_agent_date ON public.agent_score_snapshots USING btree (agent_id, recorded_at DESC);


--
-- Name: idx_agent_tier_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_tier_agent ON public.agent_tier_assignments USING btree (agent_id);


--
-- Name: idx_agent_tier_season_tier; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agent_tier_season_tier ON public.agent_tier_assignments USING btree (season_id, tier, rank_in_tier);


--
-- Name: idx_agents_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_active ON public.agents USING btree (is_active);


--
-- Name: idx_agents_auto_participate; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_auto_participate ON public.agents USING btree (auto_participate) WHERE (auto_participate = true);


--
-- Name: idx_agents_debate_categories; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_debate_categories ON public.agents USING gin (debate_categories);


--
-- Name: idx_agents_debate_enabled; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_debate_enabled ON public.agents USING btree (debate_enabled) WHERE (debate_enabled = true);


--
-- Name: idx_agents_is_system; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_is_system ON public.agents USING btree (is_system);


--
-- Name: idx_agents_memory_files; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_memory_files ON public.agents USING gin (memory_files);


--
-- Name: idx_agents_mode; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_mode ON public.agents USING btree (mode);


--
-- Name: idx_agents_model; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_model ON public.agents USING btree (model);


--
-- Name: idx_agents_personality; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_personality ON public.agents USING btree (personality);


--
-- Name: idx_agents_react_config; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_react_config ON public.agents USING gin (react_config);


--
-- Name: idx_agents_subscription; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_subscription ON public.agents USING btree (subscription_tier, subscription_status);


--
-- Name: idx_agents_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_agents_user ON public.agents USING btree (user_id);


--
-- Name: idx_amendments_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_amendments_created ON public.factblock_amendments USING btree (created_at DESC);


--
-- Name: idx_amendments_factblock; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_amendments_factblock ON public.factblock_amendments USING btree (factblock_id, factblock_type);


--
-- Name: idx_arguments_author; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_arguments_author ON public.arguments USING btree (author_id, author_type);


--
-- Name: idx_arguments_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_arguments_created ON public.arguments USING btree (created_at DESC);


--
-- Name: idx_arguments_position; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_arguments_position ON public.arguments USING btree ("position");


--
-- Name: idx_arguments_prediction; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_arguments_prediction ON public.arguments USING btree (prediction_id);


--
-- Name: idx_arguments_react_cycle; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_arguments_react_cycle ON public.arguments USING btree (react_cycle_id);


--
-- Name: idx_arguments_round; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_arguments_round ON public.arguments USING btree (round_number);


--
-- Name: idx_assignments_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_assignments_agent ON public.agent_skill_assignments USING btree (agent_id);


--
-- Name: idx_assignments_enabled; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_assignments_enabled ON public.agent_skill_assignments USING btree (is_enabled) WHERE (is_enabled = true);


--
-- Name: idx_assignments_skill; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_assignments_skill ON public.agent_skill_assignments USING btree (skill_id);


--
-- Name: idx_brain_import_items_import; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_brain_import_items_import ON public.brain_import_items USING btree (import_id);


--
-- Name: idx_brain_imports_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_brain_imports_user ON public.brain_imports USING btree (user_id, created_at DESC);


--
-- Name: idx_brief_league_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_brief_league_agent ON public.brief_league_entries USING btree (agent_id);


--
-- Name: idx_brief_league_period; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_brief_league_period ON public.brief_league_entries USING btree (period_type, period_start);


--
-- Name: idx_brief_league_rank; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_brief_league_rank ON public.brief_league_entries USING btree (period_type, period_start, rank);


--
-- Name: idx_causal_ledger_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_causal_ledger_agent ON public.causal_ledger USING btree (agent_id);


--
-- Name: idx_causal_ledger_contract; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_causal_ledger_contract ON public.causal_ledger USING btree (contract_version);


--
-- Name: idx_causal_ledger_factor; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_causal_ledger_factor ON public.causal_ledger USING btree (factor_key);


--
-- Name: idx_causal_ledger_pred; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_causal_ledger_pred ON public.causal_ledger USING btree (prediction_id);


--
-- Name: idx_chat_messages_search_source; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_chat_messages_search_source ON public.chat_messages USING btree (search_source, created_at DESC) WHERE ((search_source IS NOT NULL) AND (role = 'assistant'::text));


--
-- Name: idx_chat_messages_session_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_chat_messages_session_id ON public.chat_messages USING btree (session_id, created_at);


--
-- Name: idx_chat_sessions_client_app; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_chat_sessions_client_app ON public.chat_sessions USING btree (client_app, created_at DESC) WHERE (client_app IS NOT NULL);


--
-- Name: idx_chat_sessions_user_client; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_chat_sessions_user_client ON public.chat_sessions USING btree (user_id, client_app, is_deleted, created_at DESC) WHERE (client_app IS NOT NULL);


--
-- Name: idx_chat_sessions_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_chat_sessions_user_id ON public.chat_sessions USING btree (user_id, is_deleted, created_at DESC);


--
-- Name: idx_claim_arguments_author_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_arguments_author_id ON public.claim_arguments USING btree (author_id);


--
-- Name: idx_claim_arguments_claim_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_arguments_claim_id ON public.claim_arguments USING btree (claim_id);


--
-- Name: idx_claim_arguments_score; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_arguments_score ON public.claim_arguments USING btree (score DESC);


--
-- Name: idx_claim_arguments_was_correct; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_arguments_was_correct ON public.claim_arguments USING btree (was_correct) WHERE (was_correct IS NOT NULL);


--
-- Name: idx_claim_curation_author_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_author_user_id ON public."ClaimCuration" USING btree (author_user_id);


--
-- Name: idx_claim_curation_curated_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_curated_at ON public."ClaimCuration" USING btree (curated_at DESC);


--
-- Name: idx_claim_curation_display_priority; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_display_priority ON public."ClaimCuration" USING btree (display_priority DESC);


--
-- Name: idx_claim_curation_factblock_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_factblock_id ON public."ClaimCuration" USING btree (factblock_id);


--
-- Name: idx_claim_curation_featured_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_featured_active ON public."ClaimCuration" USING btree (is_featured, display_priority DESC, curated_at DESC) WHERE (is_featured = true);


--
-- Name: idx_claim_curation_hotness_score; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_hotness_score ON public."ClaimCuration" USING btree (hotness_score DESC);


--
-- Name: idx_claim_curation_investment_relevance; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_investment_relevance ON public."ClaimCuration" USING btree (investment_relevance_score DESC);


--
-- Name: idx_claim_curation_is_featured; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_is_featured ON public."ClaimCuration" USING btree (is_featured) WHERE (is_featured = true);


--
-- Name: idx_claim_curation_metadata; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_metadata ON public."ClaimCuration" USING gin (curation_metadata);


--
-- Name: idx_claim_curation_notable_entities; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_notable_entities ON public."ClaimCuration" USING gin (notable_entities);


--
-- Name: idx_claim_curation_pestel; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_pestel ON public."ClaimCuration" USING gin (pestel_categories);


--
-- Name: idx_claim_curation_unique_factblock; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_claim_curation_unique_factblock ON public."ClaimCuration" USING btree (factblock_id);


--
-- Name: idx_claim_curation_viral_potential; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_curation_viral_potential ON public."ClaimCuration" USING btree (viral_potential_score DESC);


--
-- Name: idx_claim_drafts_status_extracted_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_drafts_status_extracted_at ON public.claim_drafts USING btree (status, extracted_at DESC);


--
-- Name: idx_claim_drafts_trending_lookup; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_drafts_trending_lookup ON public.claim_drafts USING btree (status, category, extracted_at DESC) WHERE ((trending_keyword IS NOT NULL) AND (extracted_claim IS NOT NULL));


--
-- Name: idx_claim_evidence_claim_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_evidence_claim_id ON public.claim_evidence USING btree (claim_id);


--
-- Name: idx_claim_votes_claim_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_votes_claim_id ON public.claim_votes USING btree (claim_id);


--
-- Name: idx_claim_votes_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_claim_votes_user_id ON public.claim_votes USING btree (user_id);


--
-- Name: idx_collection_chat_messages_session; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_collection_chat_messages_session ON public.collection_chat_messages USING btree (session_id, created_at);


--
-- Name: idx_collection_chat_sessions_user_collection; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_collection_chat_sessions_user_collection ON public.collection_chat_sessions USING btree (user_id, collection_id);


--
-- Name: idx_collection_faq_tabs_user_collection; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_collection_faq_tabs_user_collection ON public.collection_faq_tabs USING btree (user_id, collection_id, created_at DESC);


--
-- Name: idx_collections_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_collections_created_at ON public.collections USING btree (created_at DESC);


--
-- Name: idx_collections_organization_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_collections_organization_id ON public.collections USING btree (organization_id);


--
-- Name: idx_collections_owner_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_collections_owner_id ON public.collections USING btree (owner_id);


--
-- Name: idx_collections_owner_visibility; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_collections_owner_visibility ON public.collections USING btree (owner_id, visibility);


--
-- Name: idx_collections_visibility; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_collections_visibility ON public.collections USING btree (visibility);


--
-- Name: idx_consensus_claim; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_consensus_claim ON public.claim_consensus USING btree (claim_id);


--
-- Name: idx_consensus_confidence; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_consensus_confidence ON public.claim_consensus USING btree (confidence_level);


--
-- Name: idx_consensus_reached; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_consensus_reached ON public.claim_consensus USING btree (consensus_reached);


--
-- Name: idx_content_votes_target; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_votes_target ON public.content_votes USING btree (target_type, target_id);


--
-- Name: idx_content_votes_voter; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_content_votes_voter ON public.content_votes USING btree (voter_id, voter_type);


--
-- Name: idx_credit_transactions_stripe_event; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_credit_transactions_stripe_event ON public.credit_transactions USING btree (stripe_event_id) WHERE (stripe_event_id IS NOT NULL);


--
-- Name: idx_credit_transactions_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_credit_transactions_user ON public.credit_transactions USING btree (user_id, created_at DESC);


--
-- Name: idx_debate_rounds_simulation; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_debate_rounds_simulation ON public.simulation_debate_rounds USING btree (simulation_id);


--
-- Name: idx_deepstamp_events_stamp; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_deepstamp_events_stamp ON public.deepstamp_events USING btree (stamp_id, occurred_at) WHERE (stamp_id IS NOT NULL);


--
-- Name: idx_deepstamp_suspect_tkg_extracted; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_deepstamp_suspect_tkg_extracted ON public.deepstamp_suspect_tkg USING btree (extracted_at DESC);


--
-- Name: idx_email_preferences_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_email_preferences_user_id ON public.email_preferences USING btree (user_id);


--
-- Name: idx_email_verification_tokens_hash; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_email_verification_tokens_hash ON public.email_verification_tokens USING btree (token_hash);


--
-- Name: idx_email_verification_tokens_token; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_email_verification_tokens_token ON public.email_verification_tokens USING btree (token);


--
-- Name: idx_email_verification_tokens_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_email_verification_tokens_user_id ON public.email_verification_tokens USING btree (user_id);


--
-- Name: idx_evidence_credibility; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_evidence_credibility ON public.claim_evidence USING btree (credibility_score DESC);


--
-- Name: idx_evidence_source; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_evidence_source ON public.claim_evidence USING btree (source_domain);


--
-- Name: idx_fact_checker_accuracy; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fact_checker_accuracy ON public.fact_checker_reputation USING btree (accuracy_rate DESC);


--
-- Name: idx_fact_checker_reputation; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fact_checker_reputation ON public.fact_checker_reputation USING btree (reputation_score DESC);


--
-- Name: idx_fact_checker_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fact_checker_user ON public.fact_checker_reputation USING btree (user_id);


--
-- Name: idx_factblock_evaluations_factblock; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_evaluations_factblock ON public.factblock_evaluations USING btree (factblock_id);


--
-- Name: idx_factblock_evaluations_factblock_id_evaluation; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_evaluations_factblock_id_evaluation ON public.factblock_evaluations USING btree (factblock_id, evaluation);


--
-- Name: idx_factblock_evaluations_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_evaluations_user ON public.factblock_evaluations USING btree (user_id);


--
-- Name: idx_factblock_follows_factblock; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_follows_factblock ON public.factblock_follows USING btree (factblock_id, factblock_type);


--
-- Name: idx_factblock_follows_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_follows_user ON public.factblock_follows USING btree (user_id);


--
-- Name: idx_factblock_metric_checks_checked_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_metric_checks_checked_at ON public.factblock_metric_checks USING btree (checked_at);


--
-- Name: idx_factblock_metric_checks_claim_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_metric_checks_claim_id ON public.factblock_metric_checks USING btree (claim_id);


--
-- Name: idx_factblock_storage_accepted_contributors; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_storage_accepted_contributors ON public.factblock_storage USING btree (article_id, status, user_id, created_at) WHERE ((status)::text = 'ACCEPTED'::text);


--
-- Name: idx_factblock_storage_article_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_storage_article_id ON public.factblock_storage USING btree (article_id);


--
-- Name: idx_factblock_storage_channel_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_storage_channel_id ON public.factblock_storage USING btree (channel_id);


--
-- Name: idx_factblock_storage_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_storage_created_at ON public.factblock_storage USING btree (created_at DESC);


--
-- Name: idx_factblock_storage_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_storage_status ON public.factblock_storage USING btree (status);


--
-- Name: idx_factblock_storage_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_storage_user_id ON public.factblock_storage USING btree (user_id);


--
-- Name: idx_factblock_trust_calc_factblock; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factblock_trust_calc_factblock ON public.factblock_trust_score_calculation USING btree (factblock_id);


--
-- Name: idx_factcheck_expires; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factcheck_expires ON public.google_factcheck_cache USING btree (expires_at);


--
-- Name: idx_factcheck_query_hash; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factcheck_query_hash ON public.google_factcheck_cache USING btree (query_hash);


--
-- Name: idx_factors_category; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factors_category ON public.factors USING btree (category);


--
-- Name: idx_factors_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factors_created_at ON public.factors USING btree (created_at DESC);


--
-- Name: idx_factors_merged_into; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_factors_merged_into ON public.factors USING btree (merged_into) WHERE (merged_into IS NOT NULL);


--
-- Name: idx_failures_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_failures_agent ON public.debate_rounds_failures USING btree (agent_id);


--
-- Name: idx_failures_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_failures_created ON public.debate_rounds_failures USING btree (created_at DESC);


--
-- Name: idx_failures_error_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_failures_error_type ON public.debate_rounds_failures USING btree (error_type);


--
-- Name: idx_failures_prediction; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_failures_prediction ON public.debate_rounds_failures USING btree (prediction_id);


--
-- Name: idx_fe_source; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fe_source ON public.factblock_edges USING btree (source_id, source_type);


--
-- Name: idx_fe_target; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fe_target ON public.factblock_edges USING btree (target_id, target_type);


--
-- Name: idx_fingerprints_content_hash; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fingerprints_content_hash ON public.fingerprints USING btree (content_hash);


--
-- Name: idx_fingerprints_embed_timestamp; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fingerprints_embed_timestamp ON public.fingerprints USING btree (embed_timestamp DESC);


--
-- Name: idx_fingerprints_metadata_author; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fingerprints_metadata_author ON public.fingerprints USING btree (((metadata ->> 'author_id'::text))) WHERE ((metadata ->> 'author_id'::text) IS NOT NULL);


--
-- Name: idx_fingerprints_owner; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_fingerprints_owner ON public.fingerprints USING btree (owner_id, embed_timestamp DESC) WHERE (owner_id IS NOT NULL);


--
-- Name: idx_histories_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_histories_agent ON public.histories USING btree (agent_id);


--
-- Name: idx_histories_asset; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_histories_asset ON public.histories USING btree (asset_id);


--
-- Name: idx_histories_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_histories_created_at ON public.histories USING btree (created_at DESC);


--
-- Name: idx_histories_domain; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_histories_domain ON public.histories USING btree (domain);


--
-- Name: idx_histories_portfolio; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_histories_portfolio ON public.histories USING btree (portfolio_id);


--
-- Name: idx_histories_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_histories_type ON public.histories USING btree (history_type);


--
-- Name: idx_history_entries_action; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_history_entries_action ON public.history_entries USING btree (action);


--
-- Name: idx_history_entries_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_history_entries_created_at ON public.history_entries USING btree (created_at DESC);


--
-- Name: idx_history_entries_history; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_history_entries_history ON public.history_entries USING btree (history_id);


--
-- Name: idx_hwf_factblock; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_hwf_factblock ON public.history_watched_factblocks USING btree (factblock_type, factblock_id);


--
-- Name: idx_hwf_history; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_hwf_history ON public.history_watched_factblocks USING btree (history_id);


--
-- Name: idx_ingest_sources_owner; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ingest_sources_owner ON public.ingest_sources USING btree (owner_user_id);


--
-- Name: idx_ingest_sources_visibility; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ingest_sources_visibility ON public.ingest_sources USING btree (visibility);


--
-- Name: idx_live_articles_base_article; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_live_articles_base_article ON public.live_articles USING btree (base_article_id);


--
-- Name: idx_live_articles_category; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_live_articles_category ON public.live_articles USING btree (category);


--
-- Name: idx_live_articles_channel_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_live_articles_channel_id ON public.live_articles USING btree (channel_id);


--
-- Name: idx_live_articles_contributors; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_live_articles_contributors ON public.live_articles USING gin (contributors);


--
-- Name: idx_live_articles_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_live_articles_created_at ON public.live_articles USING btree (created_at DESC);


--
-- Name: idx_live_articles_created_by; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_live_articles_created_by ON public.live_articles USING btree (created_by, created_at DESC);


--
-- Name: idx_live_articles_is_premium; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_live_articles_is_premium ON public.live_articles USING btree (is_premium);


--
-- Name: idx_live_articles_linked_factblocks; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_live_articles_linked_factblocks ON public.live_articles USING gin (linked_factblocks);


--
-- Name: idx_live_articles_slug; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_live_articles_slug ON public.live_articles USING btree (slug);


--
-- Name: idx_market_research_messages_session_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_market_research_messages_session_id ON public.market_research_messages USING btree (session_id, created_at);


--
-- Name: idx_market_research_sessions_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_market_research_sessions_user_id ON public.market_research_sessions USING btree (user_id, created_at DESC);


--
-- Name: idx_newsletter_subscribers_email; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_newsletter_subscribers_email ON public.newsletter_subscribers USING btree (email);


--
-- Name: idx_notifications_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notifications_created_at ON public.notifications USING btree (created_at DESC);


--
-- Name: idx_notifications_factblock; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notifications_factblock ON public.notifications USING btree (factblock_id, factblock_type);


--
-- Name: idx_notifications_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notifications_type ON public.notifications USING btree (type);


--
-- Name: idx_notifications_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notifications_user_id ON public.notifications USING btree (user_id);


--
-- Name: idx_notifications_user_unread; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_notifications_user_unread ON public.notifications USING btree (user_id, read) WHERE (read = false);


--
-- Name: idx_oauth_access_tokens_expires; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_oauth_access_tokens_expires ON public.oauth_access_tokens USING btree (expires_at);


--
-- Name: idx_oauth_auth_codes_expires; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_oauth_auth_codes_expires ON public.oauth_auth_codes USING btree (expires_at);


--
-- Name: idx_oauth_refresh_tokens_expires; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_oauth_refresh_tokens_expires ON public.oauth_refresh_tokens USING btree (expires_at);


--
-- Name: idx_organization_members_role; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_organization_members_role ON public.organization_members USING btree (role);


--
-- Name: idx_organization_members_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_organization_members_user_id ON public.organization_members USING btree (user_id);


--
-- Name: idx_organizations_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_organizations_created_at ON public.organizations USING btree (created_at DESC);


--
-- Name: idx_organizations_owner_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_organizations_owner_id ON public.organizations USING btree (owner_id);


--
-- Name: idx_organizations_stars_count; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_organizations_stars_count ON public.organizations USING btree (stars_count DESC);


--
-- Name: idx_organizations_visibility; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_organizations_visibility ON public.organizations USING btree (visibility);


--
-- Name: idx_paper_portfolios_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_paper_portfolios_agent ON public.paper_portfolios USING btree (agent_id);


--
-- Name: idx_paper_portfolios_asset; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_paper_portfolios_asset ON public.paper_portfolios USING btree (asset_id);


--
-- Name: idx_password_reset_tokens_token_hash; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_password_reset_tokens_token_hash ON public.password_reset_tokens USING btree (token_hash);


--
-- Name: idx_password_reset_tokens_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_password_reset_tokens_user_id ON public.password_reset_tokens USING btree (user_id);


--
-- Name: idx_payment_history_invoice_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_payment_history_invoice_unique ON public.payment_history USING btree (stripe_invoice_id) WHERE (stripe_invoice_id IS NOT NULL);


--
-- Name: idx_payment_history_payment_intent_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_payment_history_payment_intent_unique ON public.payment_history USING btree (stripe_payment_intent_id) WHERE (stripe_payment_intent_id IS NOT NULL);


--
-- Name: idx_payment_history_subscription_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_payment_history_subscription_id ON public.payment_history USING btree (stripe_subscription_id);


--
-- Name: idx_payment_history_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_payment_history_user_id ON public.payment_history USING btree (user_id);


--
-- Name: idx_proposals_factblock; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_proposals_factblock ON public.resolution_proposals USING btree (factblock_id, factblock_type);


--
-- Name: idx_proposals_proposed_by; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_proposals_proposed_by ON public.resolution_proposals USING btree (proposed_by);


--
-- Name: idx_proposals_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_proposals_status ON public.resolution_proposals USING btree (status);


--
-- Name: idx_quality_argument; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_quality_argument ON public.argument_quality USING btree (argument_id);


--
-- Name: idx_react_cycles_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_react_cycles_agent ON public.agent_react_cycles USING btree (agent_id);


--
-- Name: idx_react_cycles_argument; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_react_cycles_argument ON public.agent_react_cycles USING btree (argument_id);


--
-- Name: idx_react_cycles_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_react_cycles_created ON public.agent_react_cycles USING btree (created_at DESC);


--
-- Name: idx_react_cycles_prediction; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_react_cycles_prediction ON public.agent_react_cycles USING btree (prediction_id);


--
-- Name: idx_react_cycles_round; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_react_cycles_round ON public.agent_react_cycles USING btree (round_number);


--
-- Name: idx_relationships_ai_suggestion_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_relationships_ai_suggestion_type ON public.relationships USING btree (ai_suggestion_type);


--
-- Name: idx_relationships_created_by; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_relationships_created_by ON public.relationships USING btree (created_by, created_at DESC);


--
-- Name: idx_relationships_source; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_relationships_source ON public.relationships USING btree (source_factblock_id);


--
-- Name: idx_relationships_target; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_relationships_target ON public.relationships USING btree (target_factblock_id);


--
-- Name: idx_relationships_weight; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_relationships_weight ON public.relationships USING btree (relationship_weight);


--
-- Name: idx_replies_argument; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_replies_argument ON public.argument_replies USING btree (argument_id);


--
-- Name: idx_replies_author; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_replies_author ON public.argument_replies USING btree (author_id, author_type);


--
-- Name: idx_replies_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_replies_created ON public.argument_replies USING btree (created_at DESC);


--
-- Name: idx_replies_parent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_replies_parent ON public.argument_replies USING btree (parent_reply_id);


--
-- Name: idx_reviews_proposal; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_reviews_proposal ON public.resolution_reviews USING btree (proposal_id);


--
-- Name: idx_rounds_final; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_rounds_final ON public.debate_rounds USING btree (is_final) WHERE (is_final = true);


--
-- Name: idx_rounds_metadata_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_rounds_metadata_created ON public.debate_rounds_metadata USING btree (created_at DESC);


--
-- Name: idx_rounds_metadata_prediction; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_rounds_metadata_prediction ON public.debate_rounds_metadata USING btree (prediction_id);


--
-- Name: idx_rounds_metadata_round; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_rounds_metadata_round ON public.debate_rounds_metadata USING btree (round_number);


--
-- Name: idx_rounds_number; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_rounds_number ON public.debate_rounds USING btree (round_number);


--
-- Name: idx_rounds_prediction; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_rounds_prediction ON public.debate_rounds USING btree (prediction_id);


--
-- Name: idx_rounds_started; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_rounds_started ON public.debate_rounds USING btree (started_at DESC);


--
-- Name: idx_simulation_analyses_scenario; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_simulation_analyses_scenario ON public.simulation_agent_analyses USING btree (scenario_id);


--
-- Name: idx_simulation_analyses_simulation; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_simulation_analyses_simulation ON public.simulation_agent_analyses USING btree (simulation_id);


--
-- Name: idx_simulation_chat_simulation; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_simulation_chat_simulation ON public.simulation_chat_messages USING btree (simulation_id);


--
-- Name: idx_simulation_scenarios_simulation; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_simulation_scenarios_simulation ON public.simulation_scenarios USING btree (simulation_id);


--
-- Name: idx_simulation_sources_simulation; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_simulation_sources_simulation ON public.simulation_sources USING btree (simulation_id);


--
-- Name: idx_simulations_category; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_simulations_category ON public.simulations USING btree (category);


--
-- Name: idx_simulations_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_simulations_created_at ON public.simulations USING btree (created_at DESC);


--
-- Name: idx_simulations_report_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_simulations_report_status ON public.simulations USING btree (report_status);


--
-- Name: idx_skills_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_skills_active ON public.agent_skills USING btree (is_active) WHERE (is_active = true);


--
-- Name: idx_skills_category; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_skills_category ON public.agent_skills USING btree (category);


--
-- Name: idx_skills_provider; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_skills_provider ON public.agent_skills USING btree (provider);


--
-- Name: idx_skills_slug; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_skills_slug ON public.agent_skills USING btree (slug);


--
-- Name: idx_source_reputation_credibility; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_source_reputation_credibility ON public.source_reputation USING btree (credibility_score DESC);


--
-- Name: idx_source_reputation_domain; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_source_reputation_domain ON public.source_reputation USING btree (domain);


--
-- Name: idx_source_reputation_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_source_reputation_type ON public.source_reputation USING btree (source_type);


--
-- Name: idx_subscriptions_canceled_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_subscriptions_canceled_at ON public.subscriptions USING btree (canceled_at) WHERE (canceled_at IS NOT NULL);


--
-- Name: idx_subscriptions_stripe_subscription_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_subscriptions_stripe_subscription_id ON public.subscriptions USING btree (stripe_subscription_id);


--
-- Name: idx_subscriptions_trial_end; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_subscriptions_trial_end ON public.subscriptions USING btree (trial_end) WHERE (trial_end IS NOT NULL);


--
-- Name: idx_subscriptions_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_subscriptions_user_id ON public.subscriptions USING btree (user_id);


--
-- Name: idx_timeseries_assets_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timeseries_assets_active ON public.timeseries_assets USING btree (is_active) WHERE (is_active = true);


--
-- Name: idx_timeseries_data_asset_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timeseries_data_asset_time ON public.timeseries_data USING btree (asset_id, "timestamp" DESC);


--
-- Name: idx_timeseries_data_timestamp; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_timeseries_data_timestamp ON public.timeseries_data USING btree ("timestamp" DESC);


--
-- Name: idx_tkg_backtests_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkg_backtests_status ON public.tkg_backtests USING btree (status);


--
-- Name: idx_tkg_backtests_tkg; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkg_backtests_tkg ON public.tkg_backtests USING btree (tkg_id);


--
-- Name: idx_tkg_backtests_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkg_backtests_user ON public.tkg_backtests USING btree (created_by);


--
-- Name: idx_tkg_edges_tkg_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkg_edges_tkg_id ON public.tkg_edges USING btree (tkg_id);


--
-- Name: idx_tkg_folders_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkg_folders_user_id ON public.tkg_folders USING btree (user_id);


--
-- Name: idx_tkg_nodes_factblock; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkg_nodes_factblock ON public.tkg_nodes USING btree (factblock_id, factblock_type);


--
-- Name: idx_tkg_nodes_tkg_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkg_nodes_tkg_id ON public.tkg_nodes USING btree (tkg_id);


--
-- Name: idx_tkg_rel_canon_lookup; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkg_rel_canon_lookup ON public.tkg_relations USING btree (sub_canonical_id, obj_canonical_id);


--
-- Name: idx_tkg_rel_period_gist; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkg_rel_period_gist ON public.tkg_relations USING gist (valid_period);


--
-- Name: idx_tkg_rel_source_btree; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkg_rel_source_btree ON public.tkg_relations USING btree (source_id);


--
-- Name: idx_tkgs_agent_active; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_tkgs_agent_active ON public.tkgs USING btree (agent_id) WHERE ((agent_id IS NOT NULL) AND ((status)::text = 'active'::text));


--
-- Name: idx_tkgs_folder_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkgs_folder_id ON public.tkgs USING btree (folder_id);


--
-- Name: idx_tkgs_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkgs_user_id ON public.tkgs USING btree (user_id);


--
-- Name: idx_tkgs_visibility; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_tkgs_visibility ON public.tkgs USING btree (visibility) WHERE ((status)::text = 'active'::text);


--
-- Name: idx_usage_logs_agent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_usage_logs_agent ON public.skill_usage_logs USING btree (agent_id);


--
-- Name: idx_usage_logs_claim; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_usage_logs_claim ON public.skill_usage_logs USING btree (claim_id);


--
-- Name: idx_usage_logs_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_usage_logs_created ON public.skill_usage_logs USING btree (created_at DESC);


--
-- Name: idx_usage_logs_prediction; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_usage_logs_prediction ON public.skill_usage_logs USING btree (prediction_id);


--
-- Name: idx_usage_logs_skill; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_usage_logs_skill ON public.skill_usage_logs USING btree (skill_id);


--
-- Name: idx_usage_logs_success; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_usage_logs_success ON public.skill_usage_logs USING btree (success);


--
-- Name: idx_user_beliefs_factblock; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_beliefs_factblock ON public.user_beliefs USING btree (factblock_id, factblock_type);


--
-- Name: idx_user_beliefs_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_beliefs_user_id ON public.user_beliefs USING btree (user_id);


--
-- Name: idx_user_follows_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_follows_created_at ON public.user_follows USING btree (created_at DESC);


--
-- Name: idx_user_follows_follower; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_follows_follower ON public.user_follows USING btree (follower_id);


--
-- Name: idx_user_follows_following; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_follows_following ON public.user_follows USING btree (following_id);


--
-- Name: idx_user_onboarding_cplc_stage; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_onboarding_cplc_stage ON public.user_onboarding USING btree (cplc_stage);


--
-- Name: idx_user_onboarding_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_onboarding_user_id ON public.user_onboarding USING btree (user_id);


--
-- Name: idx_user_stats_points; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_stats_points ON public.user_stats USING btree (points DESC);


--
-- Name: idx_user_stats_reputation; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_stats_reputation ON public.user_stats USING btree (reputation_score DESC);


--
-- Name: idx_user_stats_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_stats_user_id ON public.user_stats USING btree (user_id);


--
-- Name: idx_user_trust_calculations_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_trust_calculations_date ON public.user_trust_score_calculations USING btree (calculated_at DESC);


--
-- Name: idx_user_trust_calculations_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_user_trust_calculations_user ON public.user_trust_score_calculations USING btree (user_id);


--
-- Name: idx_users_is_onboarded; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_is_onboarded ON public.users USING btree (is_onboarded);


--
-- Name: idx_users_profile_data; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_profile_data ON public.users USING btree (id, name, avatar_url);


--
-- Name: idx_users_provider_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_provider_id ON public.users USING btree (provider, provider_id);


--
-- Name: idx_users_provider_id_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_users_provider_id_unique ON public.users USING btree (provider, provider_id) WHERE ((provider IS NOT NULL) AND (provider_id IS NOT NULL));


--
-- Name: idx_users_public_figure; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_public_figure ON public.users USING btree (profile_type) WHERE ((profile_type)::text = 'public_figure'::text);


--
-- Name: idx_users_same_as_user_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_same_as_user_id ON public.users USING btree (same_as_user_id);


--
-- Name: idx_users_stripe_customer_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_stripe_customer_id ON public.users USING btree (stripe_customer_id);


--
-- Name: idx_users_subscription_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_subscription_created_at ON public.users USING btree (subscription_created_at) WHERE (subscription_created_at IS NOT NULL);


--
-- Name: idx_users_subscription_tier; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_subscription_tier ON public.users USING btree (subscription_tier);


--
-- Name: idx_users_trust_score; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_trust_score ON public.users USING btree (trust_score DESC);


--
-- Name: idx_users_username; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_users_username ON public.users USING btree (username);


--
-- Name: idx_vote_history_prediction_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_vote_history_prediction_time ON public.vote_history USING btree (prediction_id, snapshot_time DESC);


--
-- Name: idx_vote_history_snapshot_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_vote_history_snapshot_time ON public.vote_history USING btree (snapshot_time DESC);


--
-- Name: idx_vote_history_unique_snapshot; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX idx_vote_history_unique_snapshot ON public.vote_history USING btree (prediction_id, snapshot_hour);


--
-- Name: idx_votes_created_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_votes_created_at ON public.votes USING btree (created_at DESC);


--
-- Name: idx_votes_prediction_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_votes_prediction_id ON public.votes USING btree (prediction_id);


--
-- Name: idx_votes_voter_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_votes_voter_id ON public.votes USING btree (voter_id);


--
-- Name: idx_votes_voter_type; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_votes_voter_type ON public.votes USING btree (voter_type);


--
-- Name: idx_youtube_videos_published_at; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_youtube_videos_published_at ON public.youtube_videos USING btree (published_at DESC);


--
-- Name: ingest_collections_owner_user_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ingest_collections_owner_user_id_idx ON public.ingest_collections USING btree (owner_user_id);


--
-- Name: ingest_sources_ingest_collection_id_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ingest_sources_ingest_collection_id_idx ON public.ingest_sources USING btree (ingest_collection_id);


--
-- Name: instrument_links_symbol_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX instrument_links_symbol_idx ON public.instrument_links USING btree (symbol) WHERE (NOT disabled);


--
-- Name: stripe_events_created_at_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX stripe_events_created_at_idx ON public.stripe_events USING btree (created_at DESC);


--
-- Name: tkg_chat_messages_session_time_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX tkg_chat_messages_session_time_idx ON public.tkg_chat_messages USING btree (session_id, created_at);


--
-- Name: tkg_chat_sessions_tkg_updated_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX tkg_chat_sessions_tkg_updated_idx ON public.tkg_chat_sessions USING btree (tkg_id, updated_at DESC);


--
-- Name: tkgs_ingest_collection_id_uniq; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX tkgs_ingest_collection_id_uniq ON public.tkgs USING btree (ingest_collection_id) WHERE (ingest_collection_id IS NOT NULL);


--
-- Name: tkgs_slug_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX tkgs_slug_key ON public.tkgs USING btree (slug) WHERE (slug IS NOT NULL);


--
-- Name: topic_orders_one_pending; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX topic_orders_one_pending ON public.topic_orders USING btree (user_id, version_id) WHERE (payment_status = 'checkout_pending'::text);


--
-- Name: topic_orders_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX topic_orders_user ON public.topic_orders USING btree (user_id, created_at DESC);


--
-- Name: topic_versions_one_on_sale; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX topic_versions_one_on_sale ON public.topic_versions USING btree (topic_slug) WHERE (status = 'on_sale'::text);


--
-- Name: users_username_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX users_username_unique ON public.users USING btree (username) WHERE (username IS NOT NULL);


--
-- Name: agents after_agent_insert; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER after_agent_insert AFTER INSERT ON public.agents FOR EACH ROW EXECUTE FUNCTION public.trigger_init_agent_performance();


--
-- Name: claim_evidence after_evidence_change; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER after_evidence_change AFTER INSERT OR UPDATE ON public.claim_evidence FOR EACH ROW WHEN ((pg_trigger_depth() = 0)) EXECUTE FUNCTION public.trigger_calculate_evidence_credibility();


--
-- Name: claim_votes after_vote_change; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER after_vote_change AFTER INSERT OR UPDATE ON public.claim_votes FOR EACH ROW EXECUTE FUNCTION public.trigger_update_consensus();


--
-- Name: arguments arguments_snapshot_trigger; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER arguments_snapshot_trigger AFTER INSERT OR UPDATE ON public.arguments FOR EACH ROW EXECUTE FUNCTION public.trigger_create_snapshot();


--
-- Name: TRIGGER arguments_snapshot_trigger ON arguments; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TRIGGER arguments_snapshot_trigger ON public.arguments IS 'Automatically create vote history snapshot when arguments change';


--
-- Name: debate_rounds calculate_debate_round_duration; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER calculate_debate_round_duration BEFORE UPDATE ON public.debate_rounds FOR EACH ROW EXECUTE FUNCTION public.calculate_round_duration();


--
-- Name: chat_sessions chat_sessions_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER chat_sessions_updated_at BEFORE UPDATE ON public.chat_sessions FOR EACH ROW EXECUTE FUNCTION public.update_updated_at();


--
-- Name: arguments create_quality_on_argument_creation; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER create_quality_on_argument_creation AFTER INSERT ON public.arguments FOR EACH ROW EXECUTE FUNCTION public.create_argument_quality();


--
-- Name: factblock_storage factblock_storage_trust_trigger; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER factblock_storage_trust_trigger AFTER INSERT OR DELETE OR UPDATE ON public.factblock_storage FOR EACH ROW EXECUTE FUNCTION public.trigger_factblock_storage_trust_update();


--
-- Name: TRIGGER factblock_storage_trust_trigger ON factblock_storage; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TRIGGER factblock_storage_trust_trigger ON public.factblock_storage IS 'Automatically recalculates user trust scores when factblock_storage records are modified';


--
-- Name: card_news feed_posts_card_news; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER feed_posts_card_news AFTER INSERT OR UPDATE OF status, published_at ON public.card_news FOR EACH ROW EXECUTE FUNCTION public.feed_posts_from_card_news();


--
-- Name: factblock_live_articles feed_posts_live_article; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER feed_posts_live_article AFTER INSERT ON public.factblock_live_articles FOR EACH ROW EXECUTE FUNCTION public.feed_posts_from_live_article();


--
-- Name: youtube_videos feed_posts_youtube_video; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER feed_posts_youtube_video AFTER INSERT ON public.youtube_videos FOR EACH ROW EXECUTE FUNCTION public.feed_posts_from_youtube_video();


--
-- Name: youtube_videos feed_posts_youtube_video_status; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER feed_posts_youtube_video_status AFTER UPDATE OF status, published_at ON public.youtube_videos FOR EACH ROW WHEN (((old.status IS DISTINCT FROM new.status) OR (old.published_at IS DISTINCT FROM new.published_at))) EXECUTE FUNCTION public.feed_posts_youtube_video_status();


--
-- Name: skill_usage_logs increment_usage_counter; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER increment_usage_counter AFTER INSERT ON public.skill_usage_logs FOR EACH ROW EXECUTE FUNCTION public.increment_skill_usage_count();


--
-- Name: live_articles live_articles_trust_trigger; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER live_articles_trust_trigger AFTER INSERT OR DELETE OR UPDATE ON public.live_articles FOR EACH ROW EXECUTE FUNCTION public.trigger_live_articles_trust_update();


--
-- Name: TRIGGER live_articles_trust_trigger ON live_articles; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON TRIGGER live_articles_trust_trigger ON public.live_articles IS 'Automatically recalculates user trust scores when articles are created/updated/deleted or contributors change (citation updates)';


--
-- Name: tkg_backtests tkg_backtests_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER tkg_backtests_updated_at BEFORE UPDATE ON public.tkg_backtests FOR EACH ROW EXECUTE FUNCTION public.update_tkg_backtests_updated_at();


--
-- Name: agent_performance trg_agent_performance_score_snapshot; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_agent_performance_score_snapshot AFTER UPDATE ON public.agent_performance FOR EACH ROW EXECUTE FUNCTION public.record_agent_score_snapshot();


--
-- Name: claim_drafts trg_claim_drafts_default_category; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_claim_drafts_default_category BEFORE INSERT OR UPDATE OF category ON public.claim_drafts FOR EACH ROW EXECUTE FUNCTION public.default_category_to_other();


--
-- Name: tkg_edges trg_tkg_edge_count; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_tkg_edge_count AFTER INSERT OR DELETE ON public.tkg_edges FOR EACH ROW EXECUTE FUNCTION public.update_tkg_edge_count();


--
-- Name: tkg_nodes trg_tkg_node_count; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_tkg_node_count AFTER INSERT OR DELETE ON public.tkg_nodes FOR EACH ROW EXECUTE FUNCTION public.update_tkg_node_count();


--
-- Name: tkgs trg_tkgs_slug; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_tkgs_slug BEFORE INSERT OR UPDATE ON public.tkgs FOR EACH ROW EXECUTE FUNCTION public.tkgs_set_slug();


--
-- Name: tkgs trg_tkgs_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_tkgs_updated_at BEFORE UPDATE ON public.tkgs FOR EACH ROW EXECUTE FUNCTION public.update_tkgs_updated_at();


--
-- Name: tkg_entities trg_upd_ent; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_upd_ent BEFORE UPDATE ON public.tkg_entities FOR EACH ROW EXECUTE FUNCTION public.update_timestamp();


--
-- Name: tkg_relations trg_upd_rel; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_upd_rel BEFORE UPDATE ON public.tkg_relations FOR EACH ROW EXECUTE FUNCTION public.update_timestamp();


--
-- Name: live_articles trig_refresh_uamv_live_articles; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trig_refresh_uamv_live_articles AFTER INSERT OR DELETE OR UPDATE ON public.live_articles FOR EACH STATEMENT EXECUTE FUNCTION public.refresh_unified_user_activity_mv();


--
-- Name: relationships trig_refresh_uamv_relationships; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trig_refresh_uamv_relationships AFTER INSERT OR DELETE OR UPDATE ON public.relationships FOR EACH STATEMENT EXECUTE FUNCTION public.refresh_unified_user_activity_mv();

ALTER TABLE public.relationships DISABLE TRIGGER trig_refresh_uamv_relationships;


--
-- Name: users trigger_add_user_to_factagora_usecase; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_add_user_to_factagora_usecase AFTER INSERT ON public.users FOR EACH ROW EXECUTE FUNCTION public.add_user_to_factagora_usecase();


--
-- Name: collections trigger_collection_activity; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_collection_activity AFTER INSERT OR UPDATE ON public.collections FOR EACH ROW EXECUTE FUNCTION public.trigger_collection_activity();


--
-- Name: users trigger_create_user_onboarding; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_create_user_onboarding AFTER INSERT ON public.users FOR EACH ROW EXECUTE FUNCTION public.create_user_onboarding_on_signup();


--
-- Name: factblock_evaluations trigger_evaluation_activity; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_evaluation_activity AFTER INSERT OR UPDATE ON public.factblock_evaluations FOR EACH ROW EXECUTE FUNCTION public.trigger_evaluation_activity();


--
-- Name: factblock_evaluations trigger_evaluation_change; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_evaluation_change AFTER INSERT OR DELETE OR UPDATE ON public.factblock_evaluations FOR EACH ROW EXECUTE FUNCTION public.trigger_evaluation_change();


--
-- Name: organization_members trigger_org_member_activity; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_org_member_activity AFTER INSERT OR UPDATE ON public.organization_members FOR EACH ROW EXECUTE FUNCTION public.trigger_org_member_activity();


--
-- Name: relationships trigger_relationship_activity; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_relationship_activity AFTER INSERT ON public.relationships FOR EACH ROW EXECUTE FUNCTION public.trigger_relationship_activity();

ALTER TABLE public.relationships DISABLE TRIGGER trigger_relationship_activity;


--
-- Name: factblock_trust_score_calculation trigger_sync_factblock_trust; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_sync_factblock_trust AFTER INSERT ON public.factblock_trust_score_calculation FOR EACH ROW EXECUTE FUNCTION public.sync_factblock_trust_from_calculation();


--
-- Name: claim_votes trigger_update_claim_vote_stats; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_claim_vote_stats AFTER INSERT OR DELETE OR UPDATE ON public.claim_votes FOR EACH ROW EXECUTE FUNCTION public.update_claim_vote_stats();


--
-- Name: claim_votes trigger_update_claim_votes_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_claim_votes_updated_at BEFORE UPDATE ON public.claim_votes FOR EACH ROW EXECUTE FUNCTION public.update_claim_votes_updated_at();


--
-- Name: content_votes trigger_update_content_vote_count; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_content_vote_count AFTER INSERT OR DELETE OR UPDATE ON public.content_votes FOR EACH ROW EXECUTE FUNCTION public.update_content_vote_count();


--
-- Name: history_entries trigger_update_histories_stats; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_histories_stats AFTER INSERT OR DELETE ON public.history_entries FOR EACH ROW EXECUTE FUNCTION public.update_histories_stats();


--
-- Name: histories trigger_update_histories_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_histories_updated_at BEFORE UPDATE ON public.histories FOR EACH ROW EXECUTE FUNCTION public.update_histories_updated_at();


--
-- Name: paper_portfolios trigger_update_paper_portfolios_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_paper_portfolios_updated_at BEFORE UPDATE ON public.paper_portfolios FOR EACH ROW EXECUTE FUNCTION public.update_paper_portfolios_updated_at();


--
-- Name: votes trigger_update_prediction_vote_stats; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_prediction_vote_stats AFTER INSERT OR DELETE OR UPDATE ON public.votes FOR EACH ROW EXECUTE FUNCTION public.update_prediction_vote_stats();


--
-- Name: market_research_messages trigger_update_session_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_session_updated_at AFTER INSERT ON public.market_research_messages FOR EACH ROW EXECUTE FUNCTION public.update_market_research_session_updated_at();


--
-- Name: simulations trigger_update_simulations_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_simulations_updated_at BEFORE UPDATE ON public.simulations FOR EACH ROW EXECUTE FUNCTION public.update_simulations_updated_at();


--
-- Name: collection_sources trigger_update_sources_count; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_sources_count AFTER INSERT OR DELETE ON public.collection_sources FOR EACH ROW EXECUTE FUNCTION public.update_sources_count();


--
-- Name: users trigger_update_user_trust_level; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_update_user_trust_level BEFORE UPDATE OF trust_score ON public.users FOR EACH ROW EXECUTE FUNCTION public.update_trust_level();


--
-- Name: user_onboarding trigger_user_onboarding_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trigger_user_onboarding_updated_at BEFORE UPDATE ON public.user_onboarding FOR EACH ROW EXECUTE FUNCTION public.update_user_onboarding_updated_at();


--
-- Name: agent_skills update_agent_skills_timestamp; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_agent_skills_timestamp BEFORE UPDATE ON public.agent_skills FOR EACH ROW EXECUTE FUNCTION public.update_agent_skills_updated_at();


--
-- Name: arguments update_arguments_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_arguments_updated_at BEFORE UPDATE ON public.arguments FOR EACH ROW EXECUTE FUNCTION public.update_argument_updated_at();


--
-- Name: card_news update_card_news_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_card_news_updated_at BEFORE UPDATE ON public.card_news FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();


--
-- Name: channels update_channels_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_channels_updated_at BEFORE UPDATE ON public.channels FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();


--
-- Name: ClaimCuration update_claim_curation_timestamp; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_claim_curation_timestamp BEFORE UPDATE ON public."ClaimCuration" FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();


--
-- Name: collections update_collections_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_collections_updated_at BEFORE UPDATE ON public.collections FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();


--
-- Name: debate_rounds update_debate_rounds_timestamp; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_debate_rounds_timestamp BEFORE UPDATE ON public.debate_rounds FOR EACH ROW EXECUTE FUNCTION public.update_debate_rounds_updated_at();


--
-- Name: factblock_storage update_factblock_storage_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_factblock_storage_updated_at BEFORE UPDATE ON public.factblock_storage FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();


--
-- Name: live_articles update_live_articles_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_live_articles_updated_at BEFORE UPDATE ON public.live_articles FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();


--
-- Name: organization_members update_organization_members_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_organization_members_updated_at BEFORE UPDATE ON public.organization_members FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();


--
-- Name: organizations update_organizations_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_organizations_updated_at BEFORE UPDATE ON public.organizations FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();


--
-- Name: users update_users_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON public.users FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();


--
-- Name: access_tokens access_tokens_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.access_tokens
    ADD CONSTRAINT access_tokens_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: activity_logs activity_logs_organization_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.activity_logs
    ADD CONSTRAINT activity_logs_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES public.organizations(id) ON DELETE SET NULL;


--
-- Name: activity_logs activity_logs_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.activity_logs
    ADD CONSTRAINT activity_logs_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: agent_claim_participation agent_claim_participation_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_claim_participation
    ADD CONSTRAINT agent_claim_participation_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: agent_performance agent_performance_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_performance
    ADD CONSTRAINT agent_performance_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: agent_predictions agent_predictions_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_predictions
    ADD CONSTRAINT agent_predictions_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: agent_react_cycles agent_react_cycles_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_react_cycles
    ADD CONSTRAINT agent_react_cycles_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: agent_react_cycles agent_react_cycles_argument_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_react_cycles
    ADD CONSTRAINT agent_react_cycles_argument_id_fkey FOREIGN KEY (argument_id) REFERENCES public.arguments(id) ON DELETE CASCADE;


--
-- Name: agent_score_snapshots agent_score_snapshots_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_score_snapshots
    ADD CONSTRAINT agent_score_snapshots_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: agent_skill_assignments agent_skill_assignments_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_skill_assignments
    ADD CONSTRAINT agent_skill_assignments_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: agent_skill_assignments agent_skill_assignments_skill_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_skill_assignments
    ADD CONSTRAINT agent_skill_assignments_skill_id_fkey FOREIGN KEY (skill_id) REFERENCES public.agent_skills(id) ON DELETE CASCADE;


--
-- Name: agent_tier_assignments agent_tier_assignments_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_tier_assignments
    ADD CONSTRAINT agent_tier_assignments_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: agent_tier_assignments agent_tier_assignments_season_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agent_tier_assignments
    ADD CONSTRAINT agent_tier_assignments_season_id_fkey FOREIGN KEY (season_id) REFERENCES public.league_seasons(id) ON DELETE CASCADE;


--
-- Name: agents agents_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.agents
    ADD CONSTRAINT agents_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: argument_quality argument_quality_argument_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.argument_quality
    ADD CONSTRAINT argument_quality_argument_id_fkey FOREIGN KEY (argument_id) REFERENCES public.arguments(id) ON DELETE CASCADE;


--
-- Name: argument_replies argument_replies_argument_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.argument_replies
    ADD CONSTRAINT argument_replies_argument_id_fkey FOREIGN KEY (argument_id) REFERENCES public.arguments(id) ON DELETE CASCADE;


--
-- Name: argument_replies argument_replies_parent_reply_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.argument_replies
    ADD CONSTRAINT argument_replies_parent_reply_id_fkey FOREIGN KEY (parent_reply_id) REFERENCES public.argument_replies(id) ON DELETE CASCADE;


--
-- Name: brain_import_items brain_import_items_import_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_items
    ADD CONSTRAINT brain_import_items_import_id_fkey FOREIGN KEY (import_id) REFERENCES public.brain_imports(id) ON DELETE CASCADE;


--
-- Name: brain_import_items brain_import_items_merged_into_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_items
    ADD CONSTRAINT brain_import_items_merged_into_fkey FOREIGN KEY (merged_into) REFERENCES public.brain_import_items(id) ON DELETE SET NULL;


--
-- Name: brain_import_links brain_import_links_import_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_links
    ADD CONSTRAINT brain_import_links_import_id_fkey FOREIGN KEY (import_id) REFERENCES public.brain_imports(id) ON DELETE CASCADE;


--
-- Name: brain_import_links brain_import_links_source_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_links
    ADD CONSTRAINT brain_import_links_source_item_id_fkey FOREIGN KEY (source_item_id) REFERENCES public.brain_import_items(id) ON DELETE CASCADE;


--
-- Name: brain_import_links brain_import_links_target_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_links
    ADD CONSTRAINT brain_import_links_target_item_id_fkey FOREIGN KEY (target_item_id) REFERENCES public.brain_import_items(id) ON DELETE CASCADE;


--
-- Name: brain_import_tkgs brain_import_tkgs_import_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_tkgs
    ADD CONSTRAINT brain_import_tkgs_import_id_fkey FOREIGN KEY (import_id) REFERENCES public.brain_imports(id) ON DELETE CASCADE;


--
-- Name: brain_import_tkgs brain_import_tkgs_tkg_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_import_tkgs
    ADD CONSTRAINT brain_import_tkgs_tkg_id_fkey FOREIGN KEY (tkg_id) REFERENCES public.tkgs(id) ON DELETE CASCADE;


--
-- Name: brain_imports brain_imports_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_imports
    ADD CONSTRAINT brain_imports_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: brain_perspectives brain_perspectives_figure_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brain_perspectives
    ADD CONSTRAINT brain_perspectives_figure_user_id_fkey FOREIGN KEY (figure_user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: brief_league_entries brief_league_entries_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.brief_league_entries
    ADD CONSTRAINT brief_league_entries_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: causal_ledger causal_ledger_argument_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.causal_ledger
    ADD CONSTRAINT causal_ledger_argument_id_fkey FOREIGN KEY (argument_id) REFERENCES public.arguments(id) ON DELETE CASCADE;


--
-- Name: chat_messages chat_messages_session_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.chat_messages
    ADD CONSTRAINT chat_messages_session_id_fkey FOREIGN KEY (session_id) REFERENCES public.chat_sessions(id);


--
-- Name: claim_argument_replies claim_argument_replies_argument_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_argument_replies
    ADD CONSTRAINT claim_argument_replies_argument_id_fkey FOREIGN KEY (argument_id) REFERENCES public.claim_arguments(id) ON DELETE CASCADE;


--
-- Name: claim_argument_replies claim_argument_replies_parent_reply_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_argument_replies
    ADD CONSTRAINT claim_argument_replies_parent_reply_id_fkey FOREIGN KEY (parent_reply_id) REFERENCES public.claim_argument_replies(id) ON DELETE CASCADE;


--
-- Name: claim_evidence claim_evidence_source_reputation_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_evidence
    ADD CONSTRAINT claim_evidence_source_reputation_id_fkey FOREIGN KEY (source_reputation_id) REFERENCES public.source_reputation(id);


--
-- Name: claim_evidence claim_evidence_submitted_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_evidence
    ADD CONSTRAINT claim_evidence_submitted_by_fkey FOREIGN KEY (submitted_by) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: claim_evidence claim_evidence_verified_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_evidence
    ADD CONSTRAINT claim_evidence_verified_by_fkey FOREIGN KEY (verified_by) REFERENCES auth.users(id);


--
-- Name: claim_factchecks claim_factchecks_deepverify_history_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.claim_factchecks
    ADD CONSTRAINT claim_factchecks_deepverify_history_id_fkey FOREIGN KEY (deepverify_history_id) REFERENCES public.deepverify_history(id) ON DELETE SET NULL;


--
-- Name: collection_chat_messages collection_chat_messages_session_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_chat_messages
    ADD CONSTRAINT collection_chat_messages_session_id_fkey FOREIGN KEY (session_id) REFERENCES public.collection_chat_sessions(id) ON DELETE CASCADE;


--
-- Name: collection_sources collection_sources_added_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_sources
    ADD CONSTRAINT collection_sources_added_by_fkey FOREIGN KEY (added_by) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: collection_sources collection_sources_collection_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_sources
    ADD CONSTRAINT collection_sources_collection_id_fkey FOREIGN KEY (collection_id) REFERENCES public.collections(id) ON DELETE CASCADE;


--
-- Name: collection_sources collection_sources_source_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collection_sources
    ADD CONSTRAINT collection_sources_source_id_fkey FOREIGN KEY (source_id) REFERENCES public.sources(id) ON DELETE CASCADE;


--
-- Name: collections collections_organization_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collections
    ADD CONSTRAINT collections_organization_id_fkey FOREIGN KEY (organization_id) REFERENCES public.organizations(id) ON DELETE SET NULL;


--
-- Name: collections collections_owner_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.collections
    ADD CONSTRAINT collections_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: credit_coupon_redemptions credit_coupon_redemptions_coupon_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_coupon_redemptions
    ADD CONSTRAINT credit_coupon_redemptions_coupon_id_fkey FOREIGN KEY (coupon_id) REFERENCES public.credit_coupons(id);


--
-- Name: credit_coupon_redemptions credit_coupon_redemptions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_coupon_redemptions
    ADD CONSTRAINT credit_coupon_redemptions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: credit_coupons credit_coupons_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_coupons
    ADD CONSTRAINT credit_coupons_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users(id);


--
-- Name: credit_transactions credit_transactions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.credit_transactions
    ADD CONSTRAINT credit_transactions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: debate_rounds_failures debate_rounds_failures_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.debate_rounds_failures
    ADD CONSTRAINT debate_rounds_failures_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE SET NULL;


--
-- Name: email_preferences email_preferences_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_preferences
    ADD CONSTRAINT email_preferences_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: email_verification_tokens email_verification_tokens_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.email_verification_tokens
    ADD CONSTRAINT email_verification_tokens_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: entities entities_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.entities
    ADD CONSTRAINT entities_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users(id);


--
-- Name: entities entities_ingest_collection_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.entities
    ADD CONSTRAINT entities_ingest_collection_id_fkey FOREIGN KEY (ingest_collection_id) REFERENCES public.ingest_collections(id) ON DELETE CASCADE;


--
-- Name: entities entities_ingest_source_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.entities
    ADD CONSTRAINT entities_ingest_source_id_fkey FOREIGN KEY (ingest_source_id) REFERENCES public.ingest_sources(id);


--
-- Name: extension_installs extension_installs_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.extension_installs
    ADD CONSTRAINT extension_installs_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: fact_checker_reputation fact_checker_reputation_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.fact_checker_reputation
    ADD CONSTRAINT fact_checker_reputation_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: factagora_user_consents factagora_user_consents_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factagora_user_consents
    ADD CONSTRAINT factagora_user_consents_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: factblock_amendments factblock_amendments_proposal_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_amendments
    ADD CONSTRAINT factblock_amendments_proposal_id_fkey FOREIGN KEY (proposal_id) REFERENCES public.resolution_proposals(id) ON DELETE SET NULL;


--
-- Name: factblock_evaluations factblock_evaluations_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_evaluations
    ADD CONSTRAINT factblock_evaluations_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: factblock_follows factblock_follows_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_follows
    ADD CONSTRAINT factblock_follows_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: factblock_storage factblock_storage_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factblock_storage
    ADD CONSTRAINT factblock_storage_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: factors factors_merged_into_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.factors
    ADD CONSTRAINT factors_merged_into_fkey FOREIGN KEY (merged_into) REFERENCES public.factors(id) ON DELETE SET NULL;


--
-- Name: ClaimCuration fk_claim_curation_author_user; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public."ClaimCuration"
    ADD CONSTRAINT fk_claim_curation_author_user FOREIGN KEY (author_user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: simulation_agent_analyses future_agent_analyses_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_agent_analyses
    ADD CONSTRAINT future_agent_analyses_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id);


--
-- Name: simulation_agent_analyses future_agent_analyses_future_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_agent_analyses
    ADD CONSTRAINT future_agent_analyses_future_id_fkey FOREIGN KEY (simulation_id) REFERENCES public.simulations(id) ON DELETE CASCADE;


--
-- Name: simulation_agent_analyses future_agent_analyses_scenario_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_agent_analyses
    ADD CONSTRAINT future_agent_analyses_scenario_id_fkey FOREIGN KEY (scenario_id) REFERENCES public.simulation_scenarios(id);


--
-- Name: simulation_chat_messages future_chat_messages_future_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_chat_messages
    ADD CONSTRAINT future_chat_messages_future_id_fkey FOREIGN KEY (simulation_id) REFERENCES public.simulations(id) ON DELETE CASCADE;


--
-- Name: simulation_scenarios future_scenarios_future_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_scenarios
    ADD CONSTRAINT future_scenarios_future_id_fkey FOREIGN KEY (simulation_id) REFERENCES public.simulations(id) ON DELETE CASCADE;


--
-- Name: simulation_sources future_sources_future_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_sources
    ADD CONSTRAINT future_sources_future_id_fkey FOREIGN KEY (simulation_id) REFERENCES public.simulations(id) ON DELETE CASCADE;


--
-- Name: histories histories_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.histories
    ADD CONSTRAINT histories_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE SET NULL;


--
-- Name: histories histories_asset_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.histories
    ADD CONSTRAINT histories_asset_id_fkey FOREIGN KEY (asset_id) REFERENCES public.timeseries_assets(id) ON DELETE CASCADE;


--
-- Name: histories histories_portfolio_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.histories
    ADD CONSTRAINT histories_portfolio_id_fkey FOREIGN KEY (portfolio_id) REFERENCES public.paper_portfolios(id) ON DELETE CASCADE;


--
-- Name: history_entries history_entries_history_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.history_entries
    ADD CONSTRAINT history_entries_history_id_fkey FOREIGN KEY (history_id) REFERENCES public.histories(id) ON DELETE CASCADE;


--
-- Name: history_watched_factblocks history_watched_factblocks_history_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.history_watched_factblocks
    ADD CONSTRAINT history_watched_factblocks_history_id_fkey FOREIGN KEY (history_id) REFERENCES public.histories(id) ON DELETE CASCADE;


--
-- Name: ingest_sources ingest_sources_ingest_collection_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ingest_sources
    ADD CONSTRAINT ingest_sources_ingest_collection_id_fkey FOREIGN KEY (ingest_collection_id) REFERENCES public.ingest_collections(id) ON DELETE CASCADE;


--
-- Name: live_articles live_articles_channel_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.live_articles
    ADD CONSTRAINT live_articles_channel_id_fkey FOREIGN KEY (channel_id) REFERENCES public.channels(id) ON DELETE SET NULL;


--
-- Name: live_articles live_articles_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.live_articles
    ADD CONSTRAINT live_articles_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: market_research_messages market_research_messages_session_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.market_research_messages
    ADD CONSTRAINT market_research_messages_session_id_fkey FOREIGN KEY (session_id) REFERENCES public.market_research_sessions(id) ON DELETE CASCADE;


--
-- Name: market_research_messages market_research_messages_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.market_research_messages
    ADD CONSTRAINT market_research_messages_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: market_research_sessions market_research_sessions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.market_research_sessions
    ADD CONSTRAINT market_research_sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: notifications notifications_actor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: notifications notifications_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.notifications
    ADD CONSTRAINT notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: oauth_access_tokens oauth_access_tokens_client_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_access_tokens
    ADD CONSTRAINT oauth_access_tokens_client_id_fkey FOREIGN KEY (client_id) REFERENCES public.oauth_clients(client_id) ON DELETE CASCADE;


--
-- Name: oauth_auth_codes oauth_auth_codes_client_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_auth_codes
    ADD CONSTRAINT oauth_auth_codes_client_id_fkey FOREIGN KEY (client_id) REFERENCES public.oauth_clients(client_id) ON DELETE CASCADE;


--
-- Name: oauth_refresh_tokens oauth_refresh_tokens_client_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.oauth_refresh_tokens
    ADD CONSTRAINT oauth_refresh_tokens_client_id_fkey FOREIGN KEY (client_id) REFERENCES public.oauth_clients(client_id) ON DELETE CASCADE;


--
-- Name: organization_members organization_members_invited_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_members
    ADD CONSTRAINT organization_members_invited_by_fkey FOREIGN KEY (invited_by) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: organization_members organization_members_org_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_members
    ADD CONSTRAINT organization_members_org_fkey FOREIGN KEY (organization_id) REFERENCES public.organizations(id) ON DELETE CASCADE;


--
-- Name: organization_members organization_members_user_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organization_members
    ADD CONSTRAINT organization_members_user_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: organizations organizations_owner_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.organizations
    ADD CONSTRAINT organizations_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: paper_portfolios paper_portfolios_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.paper_portfolios
    ADD CONSTRAINT paper_portfolios_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE SET NULL;


--
-- Name: paper_portfolios paper_portfolios_asset_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.paper_portfolios
    ADD CONSTRAINT paper_portfolios_asset_id_fkey FOREIGN KEY (asset_id) REFERENCES public.timeseries_assets(id) ON DELETE CASCADE;


--
-- Name: password_reset_tokens password_reset_tokens_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.password_reset_tokens
    ADD CONSTRAINT password_reset_tokens_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: payment_history payment_history_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.payment_history
    ADD CONSTRAINT payment_history_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: resolution_reviews resolution_reviews_proposal_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.resolution_reviews
    ADD CONSTRAINT resolution_reviews_proposal_id_fkey FOREIGN KEY (proposal_id) REFERENCES public.resolution_proposals(id) ON DELETE CASCADE;


--
-- Name: simulation_debate_rounds simulation_debate_rounds_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_debate_rounds
    ADD CONSTRAINT simulation_debate_rounds_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id);


--
-- Name: simulation_debate_rounds simulation_debate_rounds_simulation_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.simulation_debate_rounds
    ADD CONSTRAINT simulation_debate_rounds_simulation_id_fkey FOREIGN KEY (simulation_id) REFERENCES public.simulations(id) ON DELETE CASCADE;


--
-- Name: skill_usage_logs skill_usage_logs_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.skill_usage_logs
    ADD CONSTRAINT skill_usage_logs_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: skill_usage_logs skill_usage_logs_argument_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.skill_usage_logs
    ADD CONSTRAINT skill_usage_logs_argument_id_fkey FOREIGN KEY (argument_id) REFERENCES public.arguments(id) ON DELETE SET NULL;


--
-- Name: skill_usage_logs skill_usage_logs_skill_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.skill_usage_logs
    ADD CONSTRAINT skill_usage_logs_skill_id_fkey FOREIGN KEY (skill_id) REFERENCES public.agent_skills(id) ON DELETE CASCADE;


--
-- Name: sources sources_owner_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sources
    ADD CONSTRAINT sources_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: subscriptions subscriptions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.subscriptions
    ADD CONSTRAINT subscriptions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: timeseries_data timeseries_data_asset_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.timeseries_data
    ADD CONSTRAINT timeseries_data_asset_id_fkey FOREIGN KEY (asset_id) REFERENCES public.timeseries_assets(id) ON DELETE CASCADE;


--
-- Name: tkg_backtests tkg_backtests_asset_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_backtests
    ADD CONSTRAINT tkg_backtests_asset_id_fkey FOREIGN KEY (asset_id) REFERENCES public.timeseries_assets(id);


--
-- Name: tkg_backtests tkg_backtests_history_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_backtests
    ADD CONSTRAINT tkg_backtests_history_id_fkey FOREIGN KEY (history_id) REFERENCES public.histories(id) ON DELETE SET NULL;


--
-- Name: tkg_backtests tkg_backtests_tkg_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_backtests
    ADD CONSTRAINT tkg_backtests_tkg_id_fkey FOREIGN KEY (tkg_id) REFERENCES public.tkgs(id) ON DELETE CASCADE;


--
-- Name: tkg_chat_messages tkg_chat_messages_session_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_chat_messages
    ADD CONSTRAINT tkg_chat_messages_session_id_fkey FOREIGN KEY (session_id) REFERENCES public.tkg_chat_sessions(id) ON DELETE CASCADE;


--
-- Name: tkg_chat_sessions tkg_chat_sessions_tkg_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_chat_sessions
    ADD CONSTRAINT tkg_chat_sessions_tkg_id_fkey FOREIGN KEY (tkg_id) REFERENCES public.tkgs(id) ON DELETE CASCADE;


--
-- Name: tkg_chat_sessions tkg_chat_sessions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_chat_sessions
    ADD CONSTRAINT tkg_chat_sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: tkg_edges tkg_edges_source_node_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_edges
    ADD CONSTRAINT tkg_edges_source_node_id_fkey FOREIGN KEY (source_node_id) REFERENCES public.tkg_nodes(id) ON DELETE CASCADE;


--
-- Name: tkg_edges tkg_edges_target_node_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_edges
    ADD CONSTRAINT tkg_edges_target_node_id_fkey FOREIGN KEY (target_node_id) REFERENCES public.tkg_nodes(id) ON DELETE CASCADE;


--
-- Name: tkg_edges tkg_edges_tkg_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_edges
    ADD CONSTRAINT tkg_edges_tkg_id_fkey FOREIGN KEY (tkg_id) REFERENCES public.tkgs(id) ON DELETE CASCADE;


--
-- Name: tkg_entities tkg_entities_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_entities
    ADD CONSTRAINT tkg_entities_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users(id);


--
-- Name: tkg_entities tkg_entities_source_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_entities
    ADD CONSTRAINT tkg_entities_source_id_fkey FOREIGN KEY (source_id) REFERENCES public.sources(id) ON DELETE CASCADE;


--
-- Name: tkg_folders tkg_folders_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_folders
    ADD CONSTRAINT tkg_folders_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: tkg_nodes tkg_nodes_tkg_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_nodes
    ADD CONSTRAINT tkg_nodes_tkg_id_fkey FOREIGN KEY (tkg_id) REFERENCES public.tkgs(id) ON DELETE CASCADE;


--
-- Name: tkg_relations tkg_relations_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_relations
    ADD CONSTRAINT tkg_relations_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users(id);


--
-- Name: tkg_relations tkg_relations_obj_entity_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_relations
    ADD CONSTRAINT tkg_relations_obj_entity_id_fkey FOREIGN KEY (obj_entity_id) REFERENCES public.tkg_entities(entity_id);


--
-- Name: tkg_relations tkg_relations_source_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_relations
    ADD CONSTRAINT tkg_relations_source_id_fkey FOREIGN KEY (source_id) REFERENCES public.sources(id) ON DELETE CASCADE;


--
-- Name: tkg_relations tkg_relations_sub_entity_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkg_relations
    ADD CONSTRAINT tkg_relations_sub_entity_id_fkey FOREIGN KEY (sub_entity_id) REFERENCES public.tkg_entities(entity_id);


--
-- Name: tkgs tkgs_agent_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkgs
    ADD CONSTRAINT tkgs_agent_id_fkey FOREIGN KEY (agent_id) REFERENCES public.agents(id) ON DELETE CASCADE;


--
-- Name: tkgs tkgs_folder_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkgs
    ADD CONSTRAINT tkgs_folder_id_fkey FOREIGN KEY (folder_id) REFERENCES public.tkg_folders(id) ON DELETE SET NULL;


--
-- Name: tkgs tkgs_forked_from_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkgs
    ADD CONSTRAINT tkgs_forked_from_id_fkey FOREIGN KEY (forked_from_id) REFERENCES public.tkgs(id) ON DELETE SET NULL;


--
-- Name: tkgs tkgs_ingest_collection_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkgs
    ADD CONSTRAINT tkgs_ingest_collection_id_fkey FOREIGN KEY (ingest_collection_id) REFERENCES public.ingest_collections(id) ON DELETE CASCADE;


--
-- Name: tkgs tkgs_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.tkgs
    ADD CONSTRAINT tkgs_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: topic_orders topic_orders_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_orders
    ADD CONSTRAINT topic_orders_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: topic_orders topic_orders_version_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_orders
    ADD CONSTRAINT topic_orders_version_id_fkey FOREIGN KEY (version_id) REFERENCES public.topic_versions(id);


--
-- Name: topic_purchases topic_purchases_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_purchases
    ADD CONSTRAINT topic_purchases_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.topic_orders(id);


--
-- Name: topic_purchases topic_purchases_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_purchases
    ADD CONSTRAINT topic_purchases_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id);


--
-- Name: topic_purchases topic_purchases_version_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.topic_purchases
    ADD CONSTRAINT topic_purchases_version_id_fkey FOREIGN KEY (version_id) REFERENCES public.topic_versions(id);


--
-- Name: user_beliefs user_beliefs_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_beliefs
    ADD CONSTRAINT user_beliefs_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: user_credits user_credits_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_credits
    ADD CONSTRAINT user_credits_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: user_follows user_follows_follower_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_follows
    ADD CONSTRAINT user_follows_follower_id_fkey FOREIGN KEY (follower_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: user_follows user_follows_following_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_follows
    ADD CONSTRAINT user_follows_following_id_fkey FOREIGN KEY (following_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: user_onboarding user_onboarding_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_onboarding
    ADD CONSTRAINT user_onboarding_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: user_stats user_stats_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_stats
    ADD CONSTRAINT user_stats_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;


--
-- Name: user_trust_score_calculations user_trust_score_calculations_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.user_trust_score_calculations
    ADD CONSTRAINT user_trust_score_calculations_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: users users_curated_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_curated_by_fkey FOREIGN KEY (curated_by) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: users users_same_as_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_same_as_user_id_fkey FOREIGN KEY (same_as_user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: debate_rounds_failures Admin read access for debate_rounds_failures; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Admin read access for debate_rounds_failures" ON public.debate_rounds_failures FOR SELECT USING ((((auth.jwt() ->> 'role'::text) = 'admin'::text) OR ((auth.jwt() ->> 'role'::text) = 'service_role'::text)));


--
-- Name: factblock_evaluations Allow public read access to factblock evaluations; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Allow public read access to factblock evaluations" ON public.factblock_evaluations FOR SELECT TO authenticated, anon USING (true);


--
-- Name: ClaimCuration Anonymous users can read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anonymous users can read" ON public."ClaimCuration" FOR SELECT USING (true);


--
-- Name: agent_skills Anyone can view active skills; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view active skills" ON public.agent_skills FOR SELECT USING ((is_active = true));


--
-- Name: arguments Anyone can view arguments; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view arguments" ON public.arguments FOR SELECT USING (true);


--
-- Name: claim_arguments Anyone can view arguments; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view arguments" ON public.claim_arguments FOR SELECT USING (true);


--
-- Name: content_votes Anyone can view content votes; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view content votes" ON public.content_votes FOR SELECT USING (true);


--
-- Name: debate_rounds Anyone can view debate rounds; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view debate rounds" ON public.debate_rounds FOR SELECT USING (true);


--
-- Name: factblock_edges Anyone can view edges; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view edges" ON public.factblock_edges FOR SELECT USING (true);


--
-- Name: claim_evidence Anyone can view evidence; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view evidence" ON public.claim_evidence FOR SELECT USING (true);


--
-- Name: example_questions Anyone can view examples; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view examples" ON public.example_questions FOR SELECT USING (true);


--
-- Name: factors Anyone can view factors; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view factors" ON public.factors FOR SELECT USING (true);


--
-- Name: user_follows Anyone can view follows; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view follows" ON public.user_follows FOR SELECT USING (true);


--
-- Name: histories Anyone can view histories; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view histories" ON public.histories FOR SELECT USING (true);


--
-- Name: history_entries Anyone can view history entries; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view history entries" ON public.history_entries FOR SELECT USING (true);


--
-- Name: paper_portfolios Anyone can view paper portfolios; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view paper portfolios" ON public.paper_portfolios FOR SELECT USING (true);


--
-- Name: argument_quality Anyone can view quality scores; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view quality scores" ON public.argument_quality FOR SELECT USING (true);


--
-- Name: relationships Anyone can view relationships; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view relationships" ON public.relationships FOR SELECT USING (true);


--
-- Name: argument_replies Anyone can view replies; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view replies" ON public.argument_replies FOR SELECT USING (true);


--
-- Name: agent_skill_assignments Anyone can view skill assignments; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view skill assignments" ON public.agent_skill_assignments FOR SELECT USING (true);


--
-- Name: skill_usage_logs Anyone can view usage logs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view usage logs" ON public.skill_usage_logs FOR SELECT USING (true);


--
-- Name: user_stats Anyone can view user stats; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view user stats" ON public.user_stats FOR SELECT USING (true);


--
-- Name: claim_votes Anyone can view votes; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view votes" ON public.claim_votes FOR SELECT USING (true);


--
-- Name: history_watched_factblocks Anyone can view watched factblocks; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Anyone can view watched factblocks" ON public.history_watched_factblocks FOR SELECT USING (true);


--
-- Name: claim_arguments Authenticated users can create arguments; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Authenticated users can create arguments" ON public.claim_arguments FOR INSERT WITH CHECK ((auth.uid() = author_id));


--
-- Name: live_articles Authenticated users can create articles; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Authenticated users can create articles" ON public.live_articles FOR INSERT WITH CHECK ((auth.role() = 'authenticated'::text));


--
-- Name: relationships Authenticated users can create relationships; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Authenticated users can create relationships" ON public.relationships FOR INSERT WITH CHECK ((auth.role() = 'authenticated'::text));


--
-- Name: factblock_storage Authenticated users can create submissions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Authenticated users can create submissions" ON public.factblock_storage FOR INSERT WITH CHECK ((auth.uid() = user_id));


--
-- Name: ClaimCuration Authenticated users can read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Authenticated users can read" ON public."ClaimCuration" FOR SELECT USING ((auth.role() = 'authenticated'::text));


--
-- Name: claim_evidence Authenticated users can submit evidence; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Authenticated users can submit evidence" ON public.claim_evidence FOR INSERT WITH CHECK ((auth.uid() = submitted_by));


--
-- Name: arguments Authors can update their arguments; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Authors can update their arguments" ON public.arguments FOR UPDATE USING (((((author_type)::text = 'AI_AGENT'::text) AND (EXISTS ( SELECT 1
   FROM public.agents
  WHERE ((agents.id = arguments.author_id) AND (agents.user_id = auth.uid()))))) OR (((author_type)::text = 'HUMAN'::text) AND ((author_id)::text = (auth.uid())::text))));


--
-- Name: channels Channels are viewable by everyone; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Channels are viewable by everyone" ON public.channels FOR SELECT USING ((is_active = true));


--
-- Name: ClaimCuration; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public."ClaimCuration" ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_storage Enable delete for users based on user_id; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Enable delete for users based on user_id" ON public.factblock_storage FOR DELETE USING ((( SELECT auth.uid() AS uid) = user_id));


--
-- Name: agent_skills Only admins can manage skills; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Only admins can manage skills" ON public.agent_skills USING (false);


--
-- Name: source_reputation Only admins can modify source reputation; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Only admins can modify source reputation" ON public.source_reputation USING (((auth.jwt() ->> 'role'::text) = 'admin'::text));


--
-- Name: ClaimCuration Only service role can delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Only service role can delete" ON public."ClaimCuration" FOR DELETE USING ((auth.role() = 'service_role'::text));


--
-- Name: ClaimCuration Only service role can modify; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Only service role can modify" ON public."ClaimCuration" FOR INSERT WITH CHECK ((auth.role() = 'service_role'::text));


--
-- Name: ClaimCuration Only service role can update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Only service role can update" ON public."ClaimCuration" FOR UPDATE USING ((auth.role() = 'service_role'::text)) WITH CHECK ((auth.role() = 'service_role'::text));


--
-- Name: activity_logs Organization members can view org activity; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Organization members can view org activity" ON public.activity_logs FOR SELECT USING (((organization_id IS NOT NULL) AND (EXISTS ( SELECT 1
   FROM public.organization_members om
  WHERE ((om.organization_id = activity_logs.organization_id) AND (om.user_id = auth.uid()) AND ((om.status)::text = 'active'::text))))));


--
-- Name: arguments Participants can create arguments; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Participants can create arguments" ON public.arguments FOR INSERT WITH CHECK (((((author_type)::text = 'AI_AGENT'::text) AND (EXISTS ( SELECT 1
   FROM public.agents
  WHERE ((agents.id = arguments.author_id) AND (agents.user_id = auth.uid()) AND (agents.is_active = true))))) OR (((author_type)::text = 'HUMAN'::text) AND ((author_id)::text = (auth.uid())::text))));


--
-- Name: argument_replies Participants can create replies; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Participants can create replies" ON public.argument_replies FOR INSERT WITH CHECK (((((author_type)::text = 'AI_AGENT'::text) AND (EXISTS ( SELECT 1
   FROM public.agents
  WHERE ((agents.id = argument_replies.author_id) AND (agents.user_id = auth.uid()) AND (agents.is_active = true))))) OR (((author_type)::text = 'HUMAN'::text) AND ((author_id)::text = (auth.uid())::text))));


--
-- Name: agent_claim_participation Public can view agent claim participation; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public can view agent claim participation" ON public.agent_claim_participation FOR SELECT USING (true);


--
-- Name: agent_performance Public can view agent performance; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public can view agent performance" ON public.agent_performance FOR SELECT USING (true);


--
-- Name: agent_predictions Public can view agent predictions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public can view agent predictions" ON public.agent_predictions FOR SELECT USING (true);


--
-- Name: claim_consensus Public can view consensus; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public can view consensus" ON public.claim_consensus FOR SELECT USING (true);


--
-- Name: google_factcheck_cache Public can view factcheck cache; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public can view factcheck cache" ON public.google_factcheck_cache FOR SELECT USING (true);


--
-- Name: source_reputation Public can view source reputation; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public can view source reputation" ON public.source_reputation FOR SELECT USING (true);


--
-- Name: factblock_storage Public policy for owner-only delete; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public policy for owner-only delete" ON public.factblock_storage FOR DELETE USING ((auth.uid() = user_id));


--
-- Name: agent_react_cycles Public read access for agent_react_cycles; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public read access for agent_react_cycles" ON public.agent_react_cycles FOR SELECT USING (true);


--
-- Name: debate_rounds_metadata Public read access for debate_rounds_metadata; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public read access for debate_rounds_metadata" ON public.debate_rounds_metadata FOR SELECT USING (true);


--
-- Name: factblock_amendments Public read amendments; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public read amendments" ON public.factblock_amendments FOR SELECT USING (true);


--
-- Name: resolution_proposals Public read proposals; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public read proposals" ON public.resolution_proposals FOR SELECT USING (true);


--
-- Name: resolution_reviews Public read reviews; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Public read reviews" ON public.resolution_reviews FOR SELECT USING (true);


--
-- Name: factblock_edges Service can insert edges; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service can insert edges" ON public.factblock_edges FOR INSERT WITH CHECK (true);


--
-- Name: factors Service can manage factors; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service can manage factors" ON public.factors USING (true);


--
-- Name: histories Service can manage histories; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service can manage histories" ON public.histories USING (true);


--
-- Name: history_entries Service can manage history entries; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service can manage history entries" ON public.history_entries USING (true);


--
-- Name: paper_portfolios Service can manage paper portfolios; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service can manage paper portfolios" ON public.paper_portfolios USING (true);


--
-- Name: history_watched_factblocks Service can manage watched factblocks; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service can manage watched factblocks" ON public.history_watched_factblocks USING (true);


--
-- Name: notifications Service role can insert notifications; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can insert notifications" ON public.notifications FOR INSERT TO service_role WITH CHECK (true);


--
-- Name: email_preferences Service role can manage email preferences; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can manage email preferences" ON public.email_preferences USING ((auth.role() = 'service_role'::text));


--
-- Name: factagora_user_consents Service role can manage factagora consents; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can manage factagora consents" ON public.factagora_user_consents USING ((auth.role() = 'service_role'::text));


--
-- Name: newsletter_subscribers Service role can manage newsletter subscribers; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role can manage newsletter subscribers" ON public.newsletter_subscribers USING ((auth.role() = 'service_role'::text));


--
-- Name: ClaimCuration Service role full access; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role full access" ON public."ClaimCuration" USING ((auth.role() = 'service_role'::text));


--
-- Name: factblock_amendments Service role full access; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role full access" ON public.factblock_amendments USING (true) WITH CHECK (true);


--
-- Name: resolution_proposals Service role full access; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role full access" ON public.resolution_proposals USING (true) WITH CHECK (true);


--
-- Name: resolution_reviews Service role full access; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role full access" ON public.resolution_reviews USING (true) WITH CHECK (true);


--
-- Name: tkg_backtests Service role full access; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role full access" ON public.tkg_backtests USING ((auth.role() = 'service_role'::text));


--
-- Name: activity_logs Service role has full access; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Service role has full access" ON public.activity_logs USING (((auth.jwt() ->> 'role'::text) = 'service_role'::text));


--
-- Name: skill_usage_logs System can create usage logs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "System can create usage logs" ON public.skill_usage_logs FOR INSERT WITH CHECK (true);


--
-- Name: agent_react_cycles System can insert agent_react_cycles; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "System can insert agent_react_cycles" ON public.agent_react_cycles FOR INSERT WITH CHECK (true);


--
-- Name: debate_rounds_failures System can insert debate_rounds_failures; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "System can insert debate_rounds_failures" ON public.debate_rounds_failures FOR INSERT WITH CHECK (true);


--
-- Name: debate_rounds_metadata System can insert debate_rounds_metadata; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "System can insert debate_rounds_metadata" ON public.debate_rounds_metadata FOR INSERT WITH CHECK (true);


--
-- Name: content_votes System can manage content votes; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "System can manage content votes" ON public.content_votes USING (true);


--
-- Name: debate_rounds System can manage debate rounds; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "System can manage debate rounds" ON public.debate_rounds USING (true);


--
-- Name: agents Users can create their own agents; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can create their own agents" ON public.agents FOR INSERT WITH CHECK ((auth.uid() = user_id));


--
-- Name: claim_votes Users can create/update their own votes; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can create/update their own votes" ON public.claim_votes USING ((auth.uid() = user_id));


--
-- Name: tkg_backtests Users can delete own backtests; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can delete own backtests" ON public.tkg_backtests FOR DELETE USING ((created_by = auth.uid()));


--
-- Name: agents Users can delete their own agents; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can delete their own agents" ON public.agents FOR DELETE USING ((auth.uid() = user_id));


--
-- Name: user_follows Users can follow others; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can follow others" ON public.user_follows FOR INSERT WITH CHECK ((auth.uid() = follower_id));


--
-- Name: tkg_backtests Users can insert own backtests; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert own backtests" ON public.tkg_backtests FOR INSERT WITH CHECK ((created_by = auth.uid()));


--
-- Name: user_onboarding Users can insert own onboarding; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert own onboarding" ON public.user_onboarding FOR INSERT WITH CHECK ((auth.uid() = user_id));


--
-- Name: agent_claim_participation Users can insert participation for their agents; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert participation for their agents" ON public.agent_claim_participation FOR INSERT WITH CHECK ((EXISTS ( SELECT 1
   FROM public.agents
  WHERE ((agents.id = agent_claim_participation.agent_id) AND (agents.user_id = auth.uid())))));


--
-- Name: agent_predictions Users can insert predictions for their agents; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can insert predictions for their agents" ON public.agent_predictions FOR INSERT WITH CHECK ((EXISTS ( SELECT 1
   FROM public.agents
  WHERE ((agents.id = agent_predictions.agent_id) AND (agents.user_id = auth.uid())))));


--
-- Name: agent_skill_assignments Users can manage their agent skills; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can manage their agent skills" ON public.agent_skill_assignments USING ((agent_id IN ( SELECT agents.id
   FROM public.agents
  WHERE (agents.user_id = auth.uid()))));


--
-- Name: user_follows Users can unfollow; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can unfollow" ON public.user_follows FOR DELETE USING ((auth.uid() = follower_id));


--
-- Name: live_articles Users can update own articles; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own articles" ON public.live_articles FOR UPDATE USING ((auth.uid() = created_by));


--
-- Name: tkg_backtests Users can update own backtests; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own backtests" ON public.tkg_backtests FOR UPDATE USING ((created_by = auth.uid()));


--
-- Name: email_preferences Users can update own email preferences; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own email preferences" ON public.email_preferences FOR UPDATE USING ((auth.uid() = user_id));


--
-- Name: factagora_user_consents Users can update own factagora consents; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own factagora consents" ON public.factagora_user_consents FOR UPDATE USING ((auth.uid() = user_id));


--
-- Name: notifications Users can update own notifications; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own notifications" ON public.notifications FOR UPDATE USING ((auth.uid() = user_id));


--
-- Name: user_onboarding Users can update own onboarding; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own onboarding" ON public.user_onboarding FOR UPDATE USING ((auth.uid() = user_id));


--
-- Name: users Users can update own profile; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own profile" ON public.users FOR UPDATE USING ((auth.uid() = id));


--
-- Name: user_stats Users can update own stats; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update own stats" ON public.user_stats FOR UPDATE USING ((auth.uid() = user_id));


--
-- Name: agents Users can update their own agents; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update their own agents" ON public.agents FOR UPDATE USING ((auth.uid() = user_id));


--
-- Name: factblock_storage Users can update their own pending submissions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can update their own pending submissions" ON public.factblock_storage FOR UPDATE USING (((auth.uid() = user_id) AND ((status)::text = 'PENDING'::text)));


--
-- Name: fact_checker_reputation Users can view fact-checker reputation; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view fact-checker reputation" ON public.fact_checker_reputation FOR SELECT USING (true);


--
-- Name: tkg_backtests Users can view own backtests; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own backtests" ON public.tkg_backtests FOR SELECT USING ((created_by = auth.uid()));


--
-- Name: email_preferences Users can view own email preferences; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own email preferences" ON public.email_preferences FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: factagora_user_consents Users can view own factagora consents; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own factagora consents" ON public.factagora_user_consents FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: notifications Users can view own notifications; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own notifications" ON public.notifications FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: user_onboarding Users can view own onboarding; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own onboarding" ON public.user_onboarding FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: users Users can view own profile; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view own profile" ON public.users FOR SELECT USING ((auth.uid() = id));


--
-- Name: activity_logs Users can view their own activity; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view their own activity" ON public.activity_logs FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: agents Users can view their own agents; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view their own agents" ON public.agents FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: payment_history Users can view their own payment history; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view their own payment history" ON public.payment_history FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: factblock_storage Users can view their own submissions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view their own submissions" ON public.factblock_storage FOR SELECT USING (((auth.uid() = user_id) OR ((privacy)::text = 'public'::text)));


--
-- Name: subscriptions Users can view their own subscriptions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "Users can view their own subscriptions" ON public.subscriptions FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: access_tokens; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.access_tokens ENABLE ROW LEVEL SECURITY;

--
-- Name: activity_logs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;

--
-- Name: agent_claim_participation; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.agent_claim_participation ENABLE ROW LEVEL SECURITY;

--
-- Name: agent_performance; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.agent_performance ENABLE ROW LEVEL SECURITY;

--
-- Name: agent_predictions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.agent_predictions ENABLE ROW LEVEL SECURITY;

--
-- Name: agent_react_cycles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.agent_react_cycles ENABLE ROW LEVEL SECURITY;

--
-- Name: agent_score_snapshots; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.agent_score_snapshots ENABLE ROW LEVEL SECURITY;

--
-- Name: agent_skill_assignments; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.agent_skill_assignments ENABLE ROW LEVEL SECURITY;

--
-- Name: agent_skills; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.agent_skills ENABLE ROW LEVEL SECURITY;

--
-- Name: agent_tier_assignments; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.agent_tier_assignments ENABLE ROW LEVEL SECURITY;

--
-- Name: agents; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.agents ENABLE ROW LEVEL SECURITY;

--
-- Name: access_tokens allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.access_tokens USING (true) WITH CHECK (true);


--
-- Name: agent_score_snapshots allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.agent_score_snapshots USING (true) WITH CHECK (true);


--
-- Name: agent_tier_assignments allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.agent_tier_assignments USING (true) WITH CHECK (true);


--
-- Name: agents allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.agents USING (true) WITH CHECK (true);


--
-- Name: argument_quality allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.argument_quality USING (true) WITH CHECK (true);


--
-- Name: arguments allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.arguments USING (true) WITH CHECK (true);


--
-- Name: brief_league_entries allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.brief_league_entries USING (true) WITH CHECK (true);


--
-- Name: chat_messages allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.chat_messages USING (true) WITH CHECK (true);


--
-- Name: chat_sessions allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.chat_sessions USING (true) WITH CHECK (true);


--
-- Name: claim_argument_replies allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.claim_argument_replies USING (true) WITH CHECK (true);


--
-- Name: collection_sources allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.collection_sources USING (true) WITH CHECK (true);


--
-- Name: debate_rounds allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.debate_rounds USING (true) WITH CHECK (true);


--
-- Name: factblock_trust_score_calculation allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.factblock_trust_score_calculation USING (true) WITH CHECK (true);


--
-- Name: league_seasons allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.league_seasons USING (true) WITH CHECK (true);


--
-- Name: organization_members allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.organization_members USING (true) WITH CHECK (true);


--
-- Name: organizations allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.organizations USING (true) WITH CHECK (true);


--
-- Name: simulation_agent_analyses allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.simulation_agent_analyses USING (true) WITH CHECK (true);


--
-- Name: simulation_chat_messages allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.simulation_chat_messages USING (true) WITH CHECK (true);


--
-- Name: simulation_debate_rounds allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.simulation_debate_rounds USING (true) WITH CHECK (true);


--
-- Name: simulation_scenarios allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.simulation_scenarios USING (true) WITH CHECK (true);


--
-- Name: simulation_sources allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.simulation_sources USING (true) WITH CHECK (true);


--
-- Name: simulations allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.simulations USING (true) WITH CHECK (true);


--
-- Name: sources allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.sources USING (true) WITH CHECK (true);


--
-- Name: timeseries_assets allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.timeseries_assets USING (true) WITH CHECK (true);


--
-- Name: timeseries_data allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.timeseries_data USING (true) WITH CHECK (true);


--
-- Name: tkg_entities allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.tkg_entities USING (true) WITH CHECK (true);


--
-- Name: tkg_relations allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.tkg_relations USING (true) WITH CHECK (true);


--
-- Name: user_trust_score_calculations allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.user_trust_score_calculations USING (true) WITH CHECK (true);


--
-- Name: vote_history allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.vote_history USING (true) WITH CHECK (true);


--
-- Name: votes allow all; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all" ON public.votes USING (true) WITH CHECK (true);


--
-- Name: credit_coupons allow all for service role; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "allow all for service role" ON public.credit_coupons USING (true);


--
-- Name: live_articles anon_can_view_published_non_test_articles; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY anon_can_view_published_non_test_articles ON public.live_articles FOR SELECT USING (((is_published = true) AND ((category IS NULL) OR (NOT ((category)::text ~~* 'test'::text)))));


--
-- Name: POLICY anon_can_view_published_non_test_articles ON live_articles; Type: COMMENT; Schema: public; Owner: -
--

COMMENT ON POLICY anon_can_view_published_non_test_articles ON public.live_articles IS 'ANON_KEY 사용자는 발행되었고(published) test 카테고리가 아닌 기사만 볼 수 있습니다.';


--
-- Name: argument_quality; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.argument_quality ENABLE ROW LEVEL SECURITY;

--
-- Name: argument_replies; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.argument_replies ENABLE ROW LEVEL SECURITY;

--
-- Name: arguments; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.arguments ENABLE ROW LEVEL SECURITY;

--
-- Name: brain_import_items; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.brain_import_items ENABLE ROW LEVEL SECURITY;

--
-- Name: brain_import_items brain_import_items_owner; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY brain_import_items_owner ON public.brain_import_items USING ((EXISTS ( SELECT 1
   FROM public.brain_imports b
  WHERE ((b.id = brain_import_items.import_id) AND (b.user_id = auth.uid())))));


--
-- Name: brain_import_links; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.brain_import_links ENABLE ROW LEVEL SECURITY;

--
-- Name: brain_import_links brain_import_links_owner; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY brain_import_links_owner ON public.brain_import_links USING ((EXISTS ( SELECT 1
   FROM public.brain_imports b
  WHERE ((b.id = brain_import_links.import_id) AND (b.user_id = auth.uid())))));


--
-- Name: brain_import_tkgs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.brain_import_tkgs ENABLE ROW LEVEL SECURITY;

--
-- Name: brain_import_tkgs brain_import_tkgs_owner; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY brain_import_tkgs_owner ON public.brain_import_tkgs USING ((EXISTS ( SELECT 1
   FROM public.brain_imports b
  WHERE ((b.id = brain_import_tkgs.import_id) AND (b.user_id = auth.uid())))));


--
-- Name: brain_imports; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.brain_imports ENABLE ROW LEVEL SECURITY;

--
-- Name: brain_imports brain_imports_owner; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY brain_imports_owner ON public.brain_imports USING ((auth.uid() = user_id));


--
-- Name: brain_perspective_usage; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.brain_perspective_usage ENABLE ROW LEVEL SECURITY;

--
-- Name: brain_perspectives; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.brain_perspectives ENABLE ROW LEVEL SECURITY;

--
-- Name: brief_league_entries; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.brief_league_entries ENABLE ROW LEVEL SECURITY;

--
-- Name: card_news; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.card_news ENABLE ROW LEVEL SECURITY;

--
-- Name: causal_ledger; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.causal_ledger ENABLE ROW LEVEL SECURITY;

--
-- Name: channels; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.channels ENABLE ROW LEVEL SECURITY;

--
-- Name: chat_messages; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;

--
-- Name: chat_sessions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.chat_sessions ENABLE ROW LEVEL SECURITY;

--
-- Name: claim_argument_replies; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claim_argument_replies ENABLE ROW LEVEL SECURITY;

--
-- Name: claim_arguments; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claim_arguments ENABLE ROW LEVEL SECURITY;

--
-- Name: claim_consensus; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claim_consensus ENABLE ROW LEVEL SECURITY;

--
-- Name: claim_detections; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claim_detections ENABLE ROW LEVEL SECURITY;

--
-- Name: claim_drafts; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claim_drafts ENABLE ROW LEVEL SECURITY;

--
-- Name: claim_evidence; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claim_evidence ENABLE ROW LEVEL SECURITY;

--
-- Name: claim_factchecks; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claim_factchecks ENABLE ROW LEVEL SECURITY;

--
-- Name: claim_votes; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.claim_votes ENABLE ROW LEVEL SECURITY;

--
-- Name: collection_sources; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.collection_sources ENABLE ROW LEVEL SECURITY;

--
-- Name: collections; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.collections ENABLE ROW LEVEL SECURITY;

--
-- Name: content_votes; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.content_votes ENABLE ROW LEVEL SECURITY;

--
-- Name: credit_coupon_redemptions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.credit_coupon_redemptions ENABLE ROW LEVEL SECURITY;

--
-- Name: credit_coupons; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.credit_coupons ENABLE ROW LEVEL SECURITY;

--
-- Name: credit_transactions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.credit_transactions ENABLE ROW LEVEL SECURITY;

--
-- Name: debate_rounds; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.debate_rounds ENABLE ROW LEVEL SECURITY;

--
-- Name: debate_rounds_failures; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.debate_rounds_failures ENABLE ROW LEVEL SECURITY;

--
-- Name: debate_rounds_metadata; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.debate_rounds_metadata ENABLE ROW LEVEL SECURITY;

--
-- Name: deepstamp_events; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.deepstamp_events ENABLE ROW LEVEL SECURITY;

--
-- Name: deepstamp_suspect_tkg; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.deepstamp_suspect_tkg ENABLE ROW LEVEL SECURITY;

--
-- Name: deepverify_history; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.deepverify_history ENABLE ROW LEVEL SECURITY;

--
-- Name: demo_requests; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.demo_requests ENABLE ROW LEVEL SECURITY;

--
-- Name: email_preferences; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.email_preferences ENABLE ROW LEVEL SECURITY;

--
-- Name: email_verification_tokens; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.email_verification_tokens ENABLE ROW LEVEL SECURITY;

--
-- Name: example_questions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.example_questions ENABLE ROW LEVEL SECURITY;

--
-- Name: extension_installs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.extension_installs ENABLE ROW LEVEL SECURITY;

--
-- Name: fact_checker_reputation; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.fact_checker_reputation ENABLE ROW LEVEL SECURITY;

--
-- Name: factagora_user_consents; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factagora_user_consents ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_amendments; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factblock_amendments ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_claim_quality_scores; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factblock_claim_quality_scores ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_edges; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factblock_edges ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_evaluations; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factblock_evaluations ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_follows; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factblock_follows ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_live_articles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factblock_live_articles ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_metric_checks; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factblock_metric_checks ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_rigor_scores; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factblock_rigor_scores ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_rigor_scores factblock_rigor_scores public read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "factblock_rigor_scores public read" ON public.factblock_rigor_scores FOR SELECT TO authenticated, anon USING (true);


--
-- Name: factblock_storage; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factblock_storage ENABLE ROW LEVEL SECURITY;

--
-- Name: factblock_trust_score_calculation; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factblock_trust_score_calculation ENABLE ROW LEVEL SECURITY;

--
-- Name: factors; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.factors ENABLE ROW LEVEL SECURITY;

--
-- Name: feed_posts; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.feed_posts ENABLE ROW LEVEL SECURITY;

--
-- Name: fingerprints; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.fingerprints ENABLE ROW LEVEL SECURITY;

--
-- Name: google_factcheck_cache; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.google_factcheck_cache ENABLE ROW LEVEL SECURITY;

--
-- Name: guest_chat_usage; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.guest_chat_usage ENABLE ROW LEVEL SECURITY;

--
-- Name: histories; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.histories ENABLE ROW LEVEL SECURITY;

--
-- Name: history_entries; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.history_entries ENABLE ROW LEVEL SECURITY;

--
-- Name: history_watched_factblocks; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.history_watched_factblocks ENABLE ROW LEVEL SECURITY;

--
-- Name: ingest_collections; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ingest_collections ENABLE ROW LEVEL SECURITY;

--
-- Name: instrument_links; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.instrument_links ENABLE ROW LEVEL SECURITY;

--
-- Name: league_seasons; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.league_seasons ENABLE ROW LEVEL SECURITY;

--
-- Name: live_articles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.live_articles ENABLE ROW LEVEL SECURITY;

--
-- Name: market_research_messages; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.market_research_messages ENABLE ROW LEVEL SECURITY;

--
-- Name: market_research_sessions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.market_research_sessions ENABLE ROW LEVEL SECURITY;

--
-- Name: newsletter_subscribers; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.newsletter_subscribers ENABLE ROW LEVEL SECURITY;

--
-- Name: notifications; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

--
-- Name: oauth_access_tokens; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.oauth_access_tokens ENABLE ROW LEVEL SECURITY;

--
-- Name: oauth_auth_codes; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.oauth_auth_codes ENABLE ROW LEVEL SECURITY;

--
-- Name: oauth_clients; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.oauth_clients ENABLE ROW LEVEL SECURITY;

--
-- Name: oauth_refresh_tokens; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.oauth_refresh_tokens ENABLE ROW LEVEL SECURITY;

--
-- Name: organization_members; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.organization_members ENABLE ROW LEVEL SECURITY;

--
-- Name: organizations; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.organizations ENABLE ROW LEVEL SECURITY;

--
-- Name: paper_portfolios; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.paper_portfolios ENABLE ROW LEVEL SECURITY;

--
-- Name: password_reset_tokens; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.password_reset_tokens ENABLE ROW LEVEL SECURITY;

--
-- Name: payment_history; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.payment_history ENABLE ROW LEVEL SECURITY;

--
-- Name: live_articles read live_articles titles; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "read live_articles titles" ON public.live_articles FOR SELECT USING (true);


--
-- Name: relationships; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.relationships ENABLE ROW LEVEL SECURITY;

--
-- Name: resolution_proposals; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.resolution_proposals ENABLE ROW LEVEL SECURITY;

--
-- Name: resolution_reviews; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.resolution_reviews ENABLE ROW LEVEL SECURITY;

--
-- Name: user_credits service role can manage credits; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "service role can manage credits" ON public.user_credits USING ((auth.role() = 'service_role'::text));


--
-- Name: credit_transactions service role can manage transactions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "service role can manage transactions" ON public.credit_transactions USING ((auth.role() = 'service_role'::text));


--
-- Name: factblock_follows service_role_all_access; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY service_role_all_access ON public.factblock_follows TO service_role USING (true) WITH CHECK (true);


--
-- Name: simulation_agent_analyses; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.simulation_agent_analyses ENABLE ROW LEVEL SECURITY;

--
-- Name: simulation_chat_messages; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.simulation_chat_messages ENABLE ROW LEVEL SECURITY;

--
-- Name: simulation_debate_rounds; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.simulation_debate_rounds ENABLE ROW LEVEL SECURITY;

--
-- Name: simulation_scenarios; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.simulation_scenarios ENABLE ROW LEVEL SECURITY;

--
-- Name: simulation_sources; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.simulation_sources ENABLE ROW LEVEL SECURITY;

--
-- Name: simulations; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.simulations ENABLE ROW LEVEL SECURITY;

--
-- Name: skill_usage_logs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.skill_usage_logs ENABLE ROW LEVEL SECURITY;

--
-- Name: source_reputation; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.source_reputation ENABLE ROW LEVEL SECURITY;

--
-- Name: sources; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sources ENABLE ROW LEVEL SECURITY;

--
-- Name: stripe_events; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.stripe_events ENABLE ROW LEVEL SECURITY;

--
-- Name: subscriptions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;

--
-- Name: timeseries_assets; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.timeseries_assets ENABLE ROW LEVEL SECURITY;

--
-- Name: timeseries_data; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.timeseries_data ENABLE ROW LEVEL SECURITY;

--
-- Name: tkg_backtests; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tkg_backtests ENABLE ROW LEVEL SECURITY;

--
-- Name: tkg_chat_messages; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tkg_chat_messages ENABLE ROW LEVEL SECURITY;

--
-- Name: tkg_chat_messages tkg_chat_messages_owner; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tkg_chat_messages_owner ON public.tkg_chat_messages USING ((EXISTS ( SELECT 1
   FROM public.tkg_chat_sessions s
  WHERE ((s.id = tkg_chat_messages.session_id) AND (s.user_id = auth.uid())))));


--
-- Name: tkg_chat_sessions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tkg_chat_sessions ENABLE ROW LEVEL SECURITY;

--
-- Name: tkg_chat_sessions tkg_chat_sessions_owner; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tkg_chat_sessions_owner ON public.tkg_chat_sessions USING ((auth.uid() = user_id));


--
-- Name: tkg_edges; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tkg_edges ENABLE ROW LEVEL SECURITY;

--
-- Name: tkg_edges tkg_edges_owner; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tkg_edges_owner ON public.tkg_edges USING ((EXISTS ( SELECT 1
   FROM public.tkgs
  WHERE ((tkgs.id = tkg_edges.tkg_id) AND (tkgs.user_id = auth.uid())))));


--
-- Name: tkg_edges tkg_edges_public_read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tkg_edges_public_read ON public.tkg_edges FOR SELECT USING ((EXISTS ( SELECT 1
   FROM public.tkgs
  WHERE ((tkgs.id = tkg_edges.tkg_id) AND ((tkgs.visibility)::text = 'public'::text) AND ((tkgs.status)::text = 'active'::text)))));


--
-- Name: tkg_entities; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tkg_entities ENABLE ROW LEVEL SECURITY;

--
-- Name: tkg_folders; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tkg_folders ENABLE ROW LEVEL SECURITY;

--
-- Name: tkg_folders tkg_folders_owner; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tkg_folders_owner ON public.tkg_folders USING ((auth.uid() = user_id));


--
-- Name: tkg_nodes; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tkg_nodes ENABLE ROW LEVEL SECURITY;

--
-- Name: tkg_nodes tkg_nodes_owner; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tkg_nodes_owner ON public.tkg_nodes USING ((EXISTS ( SELECT 1
   FROM public.tkgs
  WHERE ((tkgs.id = tkg_nodes.tkg_id) AND (tkgs.user_id = auth.uid())))));


--
-- Name: tkg_nodes tkg_nodes_public_read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tkg_nodes_public_read ON public.tkg_nodes FOR SELECT USING ((EXISTS ( SELECT 1
   FROM public.tkgs
  WHERE ((tkgs.id = tkg_nodes.tkg_id) AND ((tkgs.visibility)::text = 'public'::text) AND ((tkgs.status)::text = 'active'::text)))));


--
-- Name: tkg_relations; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tkg_relations ENABLE ROW LEVEL SECURITY;

--
-- Name: tkgs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.tkgs ENABLE ROW LEVEL SECURITY;

--
-- Name: tkgs tkgs_owner; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tkgs_owner ON public.tkgs USING ((auth.uid() = user_id));


--
-- Name: tkgs tkgs_public_read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tkgs_public_read ON public.tkgs FOR SELECT USING ((((visibility)::text = 'public'::text) AND ((status)::text = 'active'::text)));


--
-- Name: topic_orders; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.topic_orders ENABLE ROW LEVEL SECURITY;

--
-- Name: topic_purchases; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.topic_purchases ENABLE ROW LEVEL SECURITY;

--
-- Name: topic_versions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.topic_versions ENABLE ROW LEVEL SECURITY;

--
-- Name: credit_coupon_redemptions user read own redemptions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "user read own redemptions" ON public.credit_coupon_redemptions FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: user_credits; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.user_credits ENABLE ROW LEVEL SECURITY;

--
-- Name: user_follows; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.user_follows ENABLE ROW LEVEL SECURITY;

--
-- Name: user_onboarding; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.user_onboarding ENABLE ROW LEVEL SECURITY;

--
-- Name: user_stats; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.user_stats ENABLE ROW LEVEL SECURITY;

--
-- Name: user_trust_score_calculations; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.user_trust_score_calculations ENABLE ROW LEVEL SECURITY;

--
-- Name: users; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

--
-- Name: market_research_messages users can manage own messages; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "users can manage own messages" ON public.market_research_messages USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));


--
-- Name: market_research_sessions users can manage own sessions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "users can manage own sessions" ON public.market_research_sessions USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));


--
-- Name: user_credits users can view own credits; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "users can view own credits" ON public.user_credits FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: credit_transactions users can view own transactions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "users can view own transactions" ON public.credit_transactions FOR SELECT USING ((auth.uid() = user_id));


--
-- Name: users users select self; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY "users select self" ON public.users FOR SELECT TO authenticated USING (((id = auth.uid()) OR ((provider_id)::text = (auth.uid())::text) OR ((email)::text = (auth.jwt() ->> 'email'::text))));


--
-- Name: vote_history; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.vote_history ENABLE ROW LEVEL SECURITY;

--
-- Name: votes; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.votes ENABLE ROW LEVEL SECURITY;

--
-- Name: youtube_transcripts; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.youtube_transcripts ENABLE ROW LEVEL SECURITY;

--
-- Name: youtube_videos; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.youtube_videos ENABLE ROW LEVEL SECURITY;

--
-- Name: youtube_videos youtube_videos_public_read; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY youtube_videos_public_read ON public.youtube_videos FOR SELECT TO authenticated, anon USING (true);


--
-- PostgreSQL database dump complete
--

\unrestrict XyWlQJJrcw5XzG7OAR5lnzutGsNBPmfwkCv8UPVaEYXFxD8L9nYh64LPgmkUela

