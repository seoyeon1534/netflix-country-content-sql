-- =====================================================================
-- 02_clean_views.sql : 전처리 VIEW
-- 흐름: raw_titles → v_titles_clean(1차 정제) → v_titles_features(2차 정제)
--       → v_title_country / v_title_genre(다중값 분해)
--       → v_matrix_country_genre_year(국가×장르×연도 매트릭스)
-- 원본 테이블은 그대로 두고, 모든 정제 결과는 VIEW로 만든다.
-- =====================================================================
USE netflix;

-- ---------------------------------------------------------------------
-- [1] 1차 정제: 공백·결측 표준화 (v_titles_clean)
-- 목적: 공백 문자열('')과 의미 없는 값들을 NULL로 통일,
--       문자열 양쪽 공백 제거로 데이터 품질 개선
-- 방법: TRIM, NULLIF 사용 / 원본 테이블은 유지하고 VIEW로 정제 결과 생성
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_titles_clean AS
SELECT
  NULLIF(TRIM(show_id), '')     AS show_id,
  NULLIF(TRIM(`type`), '')      AS type,
  NULLIF(TRIM(title), '')       AS title,
  NULLIF(TRIM(director), '')    AS director,
  NULLIF(TRIM(cast_raw), '')    AS cast_raw,
  NULLIF(TRIM(country_raw), '') AS country_raw,
  NULLIF(TRIM(date_added), '')  AS date_added_raw,
  release_year,
  NULLIF(TRIM(rating), '')      AS rating,
  NULLIF(TRIM(duration), '')    AS duration_raw,
  NULLIF(TRIM(listed_in), '')   AS listed_in,
  NULLIF(TRIM(description), '') AS description
FROM raw_titles;

-- ---------------------------------------------------------------------
-- [2] 2차 정제: 날짜·러닝타임 파생 (v_titles_features)
-- 목적: 분석 가능한 시간 변수(date_added) 생성,
--       Movie / TV Show에 따라 duration 의미를 분리
-- 방법: STR_TO_DATE로 날짜 파싱 후 연/월 파생,
--       CASE WHEN으로 Movie는 분(min), TV는 시즌(seasons) 추출
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_titles_features AS
SELECT
  c.*,

  STR_TO_DATE(c.date_added_raw, '%M %e, %Y')        AS date_added,
  YEAR(STR_TO_DATE(c.date_added_raw, '%M %e, %Y'))  AS added_year,
  MONTH(STR_TO_DATE(c.date_added_raw, '%M %e, %Y')) AS added_month,

  CASE
    WHEN c.type = 'Movie' AND c.duration_raw REGEXP '^[0-9]+ min$'
      THEN CAST(SUBSTRING_INDEX(c.duration_raw, ' ', 1) AS UNSIGNED)
    ELSE NULL
  END AS duration_min,

  CASE
    WHEN c.type = 'TV Show' AND c.duration_raw REGEXP '^[0-9]+ Season'
      THEN CAST(SUBSTRING_INDEX(c.duration_raw, ' ', 1) AS UNSIGNED)
    ELSE NULL
  END AS seasons

FROM v_titles_clean c;

-- ---------------------------------------------------------------------
-- [3] 다중 국가 분해 (v_title_country)
-- 목적: 한 작품이 여러 국가에 속하는 구조를 행 단위로 분해해
--       국가별 콘텐츠 분석이 가능하게 만들기
-- 방법: WITH RECURSIVE CTE로 쉼표 기준 문자열 분해,
--       show_id × country 형태의 정규화된 VIEW 생성
--       (앵커: 첫 번째 값 + 나머지 문자열 / 재귀: 나머지에서 다시 첫 값을 떼어냄)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_title_country AS
WITH RECURSIVE cte AS (
  SELECT
    show_id,
    TRIM(SUBSTRING_INDEX(country_raw, ',', 1)) AS country,
    CASE
      WHEN country_raw IS NULL OR INSTR(country_raw, ',') = 0 THEN NULL
      ELSE LTRIM(SUBSTRING(country_raw, INSTR(country_raw, ',') + 1))
    END AS rest
  FROM v_titles_features

  UNION ALL

  SELECT
    show_id,
    TRIM(SUBSTRING_INDEX(rest, ',', 1)) AS country,
    CASE
      WHEN rest IS NULL OR INSTR(rest, ',') = 0 THEN NULL
      ELSE LTRIM(SUBSTRING(rest, INSTR(rest, ',') + 1))
    END AS rest
  FROM cte
  WHERE rest IS NOT NULL
)
SELECT show_id, country
FROM cte
WHERE country IS NOT NULL AND country <> '';

-- ---------------------------------------------------------------------
-- [4] 다중 장르 분해 (v_title_genre)
-- 목적: listed_in의 복수 장르 구조를 장르 단위로 분석 가능하게 변환
-- 방법: 국가 분해와 동일한 재귀 CTE 방식 적용,
--       show_id × genre 구조의 VIEW 생성
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_title_genre AS
WITH RECURSIVE cte AS (
  SELECT
    show_id,
    TRIM(SUBSTRING_INDEX(listed_in, ',', 1)) AS genre,
    CASE
      WHEN listed_in IS NULL OR INSTR(listed_in, ',') = 0 THEN NULL
      ELSE LTRIM(SUBSTRING(listed_in, INSTR(listed_in, ',') + 1))
    END AS rest
  FROM v_titles_features

  UNION ALL

  SELECT
    show_id,
    TRIM(SUBSTRING_INDEX(rest, ',', 1)) AS genre,
    CASE
      WHEN rest IS NULL OR INSTR(rest, ',') = 0 THEN NULL
      ELSE LTRIM(SUBSTRING(rest, INSTR(rest, ',') + 1))
    END AS rest
  FROM cte
  WHERE rest IS NOT NULL
)
SELECT show_id, genre
FROM cte
WHERE genre IS NOT NULL AND genre <> '';

-- ---------------------------------------------------------------------
-- [5] 국가 × 장르 × 연도 매트릭스 (v_matrix_country_genre_year)
-- 목적: 넷플릭스 콘텐츠 전략을 국가·장르·연도 단위로 집계,
--       인사이트 도출용 최종 분석 테이블 구축
-- 방법: 국가/장르 분해 VIEW와 feature VIEW를 JOIN,
--       JOIN으로 행이 늘어나므로 중복 방지를 위해 COUNT(DISTINCT show_id) 사용
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_matrix_country_genre_year AS
SELECT
  f.added_year,
  c.country,
  g.genre,
  f.type,
  COUNT(DISTINCT f.show_id) AS titles_cnt
FROM v_titles_features f
JOIN v_title_country c ON c.show_id = f.show_id
JOIN v_title_genre g   ON g.show_id = f.show_id
WHERE f.added_year IS NOT NULL
GROUP BY
  f.added_year, c.country, g.genre, f.type;

-- ---------------------------------------------------------------------
-- [6] 분석 전 품질 점검 (공통 준비)
-- 목적: 분석에 들어가기 전에 행 수, added_year 범위, 핵심 컬럼 결측을 확인
-- 규칙: 국가/장르 분해 후 JOIN하면 행이 폭증하므로,
--       "작품 수"를 셀 때는 항상 COUNT(DISTINCT f.show_id)로 계산한다.
-- ---------------------------------------------------------------------
USE netflix;

SELECT COUNT(*) AS n_features FROM v_titles_features;
SELECT MIN(added_year) AS min_year, MAX(added_year) AS max_year FROM v_titles_features;
SELECT
  SUM(added_year IS NULL) AS null_added_year,
  SUM(type IS NULL)       AS null_type
FROM v_titles_features;
