-- =====================================================================
-- 03_analysis_2_type.sql
-- 분석 2. 콘텐츠 형태(Movie vs TV Show) 차이 분석
--   (1) 국가별 영화 vs 시리즈 비중: 국가마다 형태 전략이 다른지,
--       특정 국가는 시리즈 중심인지 영화 중심인지
--   (2) 장르별 콘텐츠 형태: 어떤 장르는 영화가, 어떤 장르는 TV Show가 많은지
--   (3) TV Show 시즌 수 분포: 대부분 1시즌인지,
--       특정 국가/장르는 시즌이 길어지는 경향이 있는지
-- 예시 질문
--   - 한국 콘텐츠는 영화보다 시리즈 비중이 높은가?
--   - Reality/Docu 장르는 시리즈 형태가 더 많은가?
--
-- 인사이트 도출 단계(2-1 국가별 영화 vs 시리즈 비중, 2-2 장르별 콘텐츠 형태,
-- 2-3 국가별 TV Show 시즌 수 분포)는 노션에 결과 표만 있고 별도 SQL이 없어서,
-- 이 파일에는 분석 방향 단계의 쿼리만 들어 있다.
-- =====================================================================
USE netflix;

-- ---------------------------------------------------------------------
-- 2-1. 연도별 Movie vs TV Show 비중 변화 (건수)
-- 목적: 연도별로 영화/시리즈가 각각 몇 편 추가됐는지
-- ---------------------------------------------------------------------
SELECT
  added_year,
  type,
  COUNT(DISTINCT show_id) AS titles_cnt
FROM v_titles_features
WHERE added_year IS NOT NULL
GROUP BY added_year, type
ORDER BY added_year, type;

-- ---------------------------------------------------------------------
-- 2-1 (비율). 연도별 Movie vs TV Show 비중을 비율(%)까지 한 번에
-- 목적: 연도별 전체 대비 각 형태의 점유율 계산
-- ---------------------------------------------------------------------
WITH t AS (
  SELECT added_year, type, COUNT(DISTINCT show_id) AS cnt
  FROM v_titles_features
  WHERE added_year IS NOT NULL
  GROUP BY added_year, type
),
tot AS (
  SELECT added_year, SUM(cnt) AS total_cnt
  FROM t
  GROUP BY added_year
)
SELECT
  t.added_year,
  t.type,
  t.cnt,
  ROUND(100 * t.cnt / tot.total_cnt, 2) AS share_pct
FROM t
JOIN tot ON tot.added_year = t.added_year
ORDER BY t.added_year, t.type;

-- ---------------------------------------------------------------------
-- 2-2. 국가별 영화 vs 시리즈 비중 (Top 국가 중심)
-- 목적: 국가마다 콘텐츠 형태 전략이 다른지, 시리즈 중심인지 영화 중심인지
-- ---------------------------------------------------------------------
WITH base AS (
  SELECT
    f.added_year,
    c.country,
    f.type,
    COUNT(DISTINCT f.show_id) AS cnt
  FROM v_titles_features f
  JOIN v_title_country c ON c.show_id = f.show_id
  WHERE f.added_year IS NOT NULL
  GROUP BY f.added_year, c.country, f.type
),
tot AS (
  SELECT added_year, country, SUM(cnt) AS total_cnt
  FROM base
  GROUP BY added_year, country
)
SELECT
  b.added_year, b.country, b.type, b.cnt,
  ROUND(100 * b.cnt / t.total_cnt, 2) AS share_pct
FROM base b
JOIN tot t
  ON t.added_year = b.added_year AND t.country = b.country
ORDER BY b.added_year DESC, b.country, share_pct DESC;

-- (선택) 특정 국가만 보고 싶을 때: 위 쿼리의 base CTE에 아래 조건을 추가
-- 확인 필요: 노션 원문이 "...WHERE c.country='South Korea' ..." 형태의 조각만 있어
--            완성된 쿼리가 아님. 정확히 어느 위치에 넣었는지(base의 WHERE에 AND로 추가 추정) 확인할 것
--   ... WHERE c.country = 'South Korea' ...

-- ---------------------------------------------------------------------
-- 2-3. 장르별 Movie vs TV Show 비중
-- 목적: 어떤 장르는 영화가 많고, 어떤 장르는 TV Show가 많은지
-- ---------------------------------------------------------------------
WITH base AS (
  SELECT
    f.added_year,
    g.genre,
    f.type,
    COUNT(DISTINCT f.show_id) AS cnt
  FROM v_titles_features f
  JOIN v_title_genre g ON g.show_id = f.show_id
  WHERE f.added_year IS NOT NULL
  GROUP BY f.added_year, g.genre, f.type
),
tot AS (
  SELECT added_year, genre, SUM(cnt) AS total_cnt
  FROM base
  GROUP BY added_year, genre
)
SELECT
  b.added_year, b.genre, b.type, b.cnt,
  ROUND(100 * b.cnt / t.total_cnt, 2) AS share_pct
FROM base b
JOIN tot t
  ON t.added_year = b.added_year AND t.genre = b.genre
ORDER BY b.added_year DESC, b.genre, share_pct DESC;

-- ---------------------------------------------------------------------
-- 2-4 (a). TV Show 시즌 수 분포 - 전체
-- 목적: TV Show가 대부분 1시즌인지 확인
-- ---------------------------------------------------------------------
SELECT
  seasons,
  COUNT(DISTINCT show_id) AS titles_cnt
FROM v_titles_features
WHERE type = 'TV Show' AND seasons IS NOT NULL
GROUP BY seasons
ORDER BY seasons;

-- ---------------------------------------------------------------------
-- 2-4 (b). TV Show 시즌 수 분포 - 국가별 (예: South Korea)
-- 목적: 특정 국가에서 시즌이 길어지는 경향이 있는지 확인
-- ---------------------------------------------------------------------
SELECT
  f.seasons,
  COUNT(DISTINCT f.show_id) AS titles_cnt
FROM v_titles_features f
JOIN v_title_country c ON c.show_id = f.show_id
WHERE f.type = 'TV Show'
  AND f.seasons IS NOT NULL
  AND c.country = 'South Korea'
GROUP BY f.seasons
ORDER BY f.seasons;
