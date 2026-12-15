-- =====================================================================
-- 03_analysis_3_country_genre.sql
-- 분석 3. 국가 × 장르 포트폴리오 분석
--   - 국가별 주요 장르 Top 3
--   - 국가 간 장르 구성 비교
--   - 특정 국가가 특정 장르에 집중되어 있는지
-- 예시 질문
--   - 한국 콘텐츠는 어떤 장르 비중이 높은가?
--   - 미국 콘텐츠와 비미국 콘텐츠의 장르 구성이 다른가?
--
-- 인사이트 도출 단계(3-1 국가별 장르 Top 3, 3-2 국가 간 장르 구성 비교용 매트릭스)는
-- 노션에 결과 표만 있고 별도 SQL이 없어서,
-- 이 파일에는 분석 방향 단계의 쿼리만 들어 있다.
-- =====================================================================
USE netflix;

-- ---------------------------------------------------------------------
-- 3-1. 국가별 Top 장르 (전체 기간)
-- 목적: 국가별로 어떤 장르의 작품이 많은지
-- ---------------------------------------------------------------------
SELECT
  c.country,
  g.genre,
  COUNT(DISTINCT f.show_id) AS titles_cnt
FROM v_titles_features f
JOIN v_title_country c ON c.show_id = f.show_id
JOIN v_title_genre   g ON g.show_id = f.show_id
WHERE f.added_year IS NOT NULL
GROUP BY c.country, g.genre
ORDER BY c.country, titles_cnt DESC;

-- ---------------------------------------------------------------------
-- 3-1 (보조). 국가 하나만 뽑아 "Top 10 장르"로
-- 목적: 한국(South Korea) 콘텐츠는 어떤 장르 비중이 높은가
-- ---------------------------------------------------------------------
SELECT
  g.genre,
  COUNT(DISTINCT f.show_id) AS titles_cnt
FROM v_titles_features f
JOIN v_title_country c ON c.show_id = f.show_id
JOIN v_title_genre   g ON g.show_id = f.show_id
WHERE c.country = 'South Korea'
GROUP BY g.genre
ORDER BY titles_cnt DESC
LIMIT 10;

-- ---------------------------------------------------------------------
-- 3-2. 연도별 국가 × 장르 변화
-- 목적: "포트폴리오가 바뀌었나?" — 연도에 따라 국가별 장르 구성이 달라지는지
-- (매트릭스 VIEW는 type별로 나뉘어 있으므로 SUM으로 다시 합친다)
-- ---------------------------------------------------------------------
SELECT
  added_year, country, genre,
  SUM(titles_cnt) AS titles_cnt
FROM v_matrix_country_genre_year
GROUP BY added_year, country, genre
ORDER BY added_year DESC, titles_cnt DESC;

-- ---------------------------------------------------------------------
-- 3-3. "집중도" 관점 (특정 국가가 특정 장르에 편중?)
-- 목적: 국가별 장르 점유율(%)을 계산한 뒤 상위 장르 비중 확인
--       ("상위 3장르가 전체의 몇 %를 차지하는가" 같은 요약도 가능)
-- ---------------------------------------------------------------------
WITH base AS (
  SELECT
    c.country,
    g.genre,
    COUNT(DISTINCT f.show_id) AS cnt
  FROM v_titles_features f
  JOIN v_title_country c ON c.show_id = f.show_id
  JOIN v_title_genre   g ON g.show_id = f.show_id
  WHERE f.added_year IS NOT NULL
  GROUP BY c.country, g.genre
),
tot AS (
  SELECT country, SUM(cnt) AS total_cnt
  FROM base
  GROUP BY country
)
SELECT
  b.country, b.genre, b.cnt,
  ROUND(100 * b.cnt / t.total_cnt, 2) AS share_pct
FROM base b
JOIN tot t ON t.country = b.country
ORDER BY b.country, share_pct DESC;
