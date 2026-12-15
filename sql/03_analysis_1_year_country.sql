-- =====================================================================
-- 03_analysis_1_year_country.sql
-- 분석 1. 연도별 × 국가별 콘텐츠 구성 변화
--   - 연도별 전체 콘텐츠 수 추이
--   - 연도별 국가 Top N 변화
--   - 특정 국가 콘텐츠가 언제부터 본격적으로 늘기 시작했는지
-- 예시 질문
--   - 넷플릭스 콘텐츠는 어떤 연도를 기점으로 비미국 국가 비중이 늘어났는가?
--   - 한국 콘텐츠는 어느 시점부터 눈에 띄게 증가했는가?
--
-- 인사이트 도출 단계(1-1 연도별 전체 콘텐츠 수 추이, 1-2 연도별 국가별 콘텐츠 수,
-- 1-3 국가별 연도 증감)는 노션에 결과 표만 있고 별도 SQL이 없어서,
-- 이 파일에는 분석 방향 단계의 쿼리만 들어 있다.
-- 확인 필요: 인사이트 도출 표는 "출시 연도"·11개국 기준으로 집계되어 있어
--            아래 쿼리(added_year = 넷플릭스 추가 연도, 국가 필터 없음)와 기준이 다름
-- =====================================================================
USE netflix;

-- ---------------------------------------------------------------------
-- 1-1. 연도별 전체 콘텐츠(추가 기준) 추이
-- 목적: 연도별 카탈로그 추가량 변화
-- ---------------------------------------------------------------------
SELECT
  added_year,
  COUNT(DISTINCT show_id) AS titles_cnt
FROM v_titles_features
WHERE added_year IS NOT NULL
GROUP BY added_year
ORDER BY added_year;

-- ---------------------------------------------------------------------
-- 1-2. 연도별 국가 Top N (예: Top 10)
-- 목적: 연도별로 어떤 국가가 많이 추가됐는지
-- ---------------------------------------------------------------------
SELECT
  f.added_year,
  c.country,
  COUNT(DISTINCT f.show_id) AS titles_cnt
FROM v_titles_features f
JOIN v_title_country c ON c.show_id = f.show_id
WHERE f.added_year IS NOT NULL
GROUP BY f.added_year, c.country
ORDER BY f.added_year DESC, titles_cnt DESC;

-- ---------------------------------------------------------------------
-- 1-2 (보조). 특정 연도만 필터해서 보기
-- 목적: 결과가 너무 길 때 한 연도(2020)의 국가 Top 10만 확인
-- ---------------------------------------------------------------------
SELECT
  c.country,
  COUNT(DISTINCT f.show_id) AS titles_cnt
FROM v_titles_features f
JOIN v_title_country c ON c.show_id = f.show_id
WHERE f.added_year = 2020
GROUP BY c.country
ORDER BY titles_cnt DESC
LIMIT 10;

-- ---------------------------------------------------------------------
-- 1-3. 국가별 "추세 변화" (최근 3년 vs 이전)
-- 목적: 최근에 급증한 국가 찾기 (단순하고 설득력 있음)
-- 확인 필요: 기준 연도가 2022인데, 원본 데이터의 added_year 최대값이 2021이면
--            recent_cnt가 모두 0이 된다. 02 파일 품질 점검의 max_year로 확인할 것
-- ---------------------------------------------------------------------
WITH by_country_year AS (
  SELECT
    f.added_year,
    c.country,
    COUNT(DISTINCT f.show_id) AS titles_cnt
  FROM v_titles_features f
  JOIN v_title_country c ON c.show_id = f.show_id
  WHERE f.added_year IS NOT NULL
  GROUP BY f.added_year, c.country
),
agg AS (
  SELECT
    country,
    SUM(CASE WHEN added_year >= 2022 THEN titles_cnt ELSE 0 END) AS recent_cnt,
    SUM(CASE WHEN added_year <  2022 THEN titles_cnt ELSE 0 END) AS past_cnt
  FROM by_country_year
  GROUP BY country
)
SELECT
  country, recent_cnt, past_cnt,
  (recent_cnt - past_cnt) AS diff_cnt
FROM agg
ORDER BY diff_cnt DESC
LIMIT 20;
