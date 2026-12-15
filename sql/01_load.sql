-- =====================================================================
-- 01_load.sql : 원본 데이터 적재
-- 데이터: Kaggle "Netflix Movies and TV Shows" (netflix_titles.csv)
-- =====================================================================

-- ---------------------------------------------------------------------
-- [1] 원본 테이블 생성
-- 목적: CSV 원본 데이터를 훼손 없이 그대로 보존하고,
--       이후 모든 전처리를 원본과 분리해서 진행하기 위함
-- 방법: 모든 컬럼을 문자열 중심(TEXT/VARCHAR)으로 설계,
--       데이터 타입 변환은 이후 단계(VIEW)에서 수행
-- ---------------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS netflix;
USE netflix;

CREATE TABLE raw_titles (
  show_id       VARCHAR(20),
  `type`        VARCHAR(20),
  title         VARCHAR(300),
  director      TEXT,
  cast_raw      TEXT,
  country_raw   TEXT,
  date_added    VARCHAR(50),
  release_year  INT,
  rating        VARCHAR(20),
  duration      VARCHAR(50),
  listed_in     TEXT,
  description   TEXT
);

-- ---------------------------------------------------------------------
-- [2] CSV 적재
-- 목적: CSV 파일을 MySQL 서버에 실제 데이터(row)로 적재,
--       보안 설정(secure_file_priv)을 준수하여 적재 성공 보장
-- 방법: MySQL이 허용한 폴더(secure_file_priv)로 CSV를 옮긴 뒤
--       LOAD DATA INFILE 사용, 구분자/인용부호/줄바꿈 명시
-- 참고: 경로는 Windows 기본 secure_file_priv 폴더 기준.
--       SHOW VARIABLES LIKE 'secure_file_priv'; 로 내 환경의 폴더를 확인할 것
-- ---------------------------------------------------------------------
LOAD DATA INFILE
'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/netflix_titles.csv'
INTO TABLE raw_titles
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES;
