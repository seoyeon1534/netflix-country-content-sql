-- =====================================================================
-- 03_analysis_4_turning_point.sql
-- 분석 4. 전략 변화 포인트 탐색 (전환 시점 찾기)
--   - 연도별 증가율 변화
--   - 특정 연도를 기준으로 급증/급감한 국가·장르
--   - Movie → TV Show 비중 전환 시점
-- 예시 질문
--   - 2018~2020년 사이에 콘텐츠 구성에 변화가 있었는가?
--   - 어느 시점부터 시리즈 중심 전략이 강화됐다고 볼 수 있는가?
-- 주의: 원인을 단정하지 않고 "변화가 관측된다" 수준으로만 해석한다.
--
-- 인사이트 도출 단계(4-1 연도별 국가 콘텐츠 증가율, 4-2 Movie → TV Show 비중 전환 확인)는
-- 노션에 결과 표만 있고 별도 SQL이 없어서,
-- 이 파일에는 분석 방향 단계의 쿼리만 들어 있다.
-- =====================================================================
USE netflix;

-- ---------------------------------------------------------------------
-- 4-1. 연도별 총량 증가율 (성장/둔화 포인트)
-- 목적: 전년 대비 증가율(LAG 윈도 함수)을 구해,
--       성장률이 급변하는 연도를 "전략 변화 후보 연도"로 본다
-- ---------------------------------------------------------------------
WITH y AS (
  SELECT added_year, COUNT(DISTINCT show_id) AS cnt
  FROM v_titles_features
  WHERE added_year IS NOT NULL
  GROUP BY added_year
),
lagged AS (
  SELECT
    added_year,
    cnt,
    LAG(cnt) OVER (ORDER BY added_year) AS prev_cnt
  FROM y
)
SELECT
  added_year, cnt, prev_cnt,
  ROUND(100 * (cnt - prev_cnt) / NULLIF(prev_cnt, 0), 2) AS yoy_growth_pct
FROM lagged
ORDER BY added_year;

-- ---------------------------------------------------------------------
-- 4-2. "급변 국가" 찾기 (전년 대비 증가 폭)
-- 목적: 국가별로 전년 대비 작품 수가 크게 늘어난 연도 찾기
-- ---------------------------------------------------------------------
WITH y AS (
  SELECT
    f.added_year,
    c.country,
    COUNT(DISTINCT f.show_id) AS cnt
  FROM v_titles_features f
  JOIN v_title_country c ON c.show_id = f.show_id
  WHERE f.added_year IS NOT NULL
  GROUP BY f.added_year, c.country
),
lagged AS (
  SELECT
    added_year, country, cnt,
    LAG(cnt) OVER (PARTITION BY country ORDER BY added_year) AS prev_cnt
  FROM y
)
SELECT
  added_year, country, cnt, prev_cnt,
  (cnt - prev_cnt) AS diff_cnt,
  ROUND(100 * (cnt - prev_cnt) / NULLIF(prev_cnt, 0), 2) AS yoy_growth_pct
FROM lagged
WHERE prev_cnt IS NOT NULL
ORDER BY diff_cnt DESC
LIMIT 50;

-- ---------------------------------------------------------------------
-- 4-3. "급변 장르" 찾기 (전년 대비 증가 폭)
-- 목적: 장르별로 전년 대비 작품 수가 크게 늘어난 연도 찾기
-- ---------------------------------------------------------------------
WITH y AS (
  SELECT
    f.added_year,
    g.genre,
    COUNT(DISTINCT f.show_id) AS cnt
  FROM v_titles_features f
  JOIN v_title_genre g ON g.show_id = f.show_id
  WHERE f.added_year IS NOT NULL
  GROUP BY f.added_year, g.genre
),
lagged AS (
  SELECT
    added_year, genre, cnt,
    LAG(cnt) OVER (PARTITION BY genre ORDER BY added_year) AS prev_cnt
  FROM y
)
SELECT
  added_year, genre, cnt, prev_cnt,
  (cnt - prev_cnt) AS diff_cnt,
  ROUND(100 * (cnt - prev_cnt) / NULLIF(prev_cnt, 0), 2) AS yoy_growth_pct
FROM lagged
WHERE prev_cnt IS NOT NULL
ORDER BY diff_cnt DESC
LIMIT 50;
