# SQL로 본 넷플릭스 국가별 콘텐츠 전략

**❓ 질문** 나라마다 넷플릭스 콘텐츠 공급 구조는 어떻게 다르고, 마케팅은 어떻게 달라야 할까?  
**📌 결과** 상위 10개국을 영화 중심·시리즈 중심·혼합형으로 분류. 한국은 TV Show 74%·대표 장르 24%로 시리즈 집중 → 정주행·입문작 중심 전략 제안

> 경기대 데이터 분석 동아리 SQL 스터디 최종 프로젝트 (3명). 세 명이 각자 전처리~분석~전략 전 과정을 수행한 뒤 합쳤고, 이 레포는 제가 작성한 SQL입니다.

| 기간 | 인원 / 내 역할 | 데이터 | 주요 도구 |
|---|---|---|---|
| 2025.10 ~ 2025.12 | 3명 / 전처리·분석·전략 전 과정을 각자 수행 후 합침 | Kaggle ["Netflix Movies and TV Shows"](https://www.kaggle.com/datasets/shivamb/netflix-shows), 원본 CSV는 레포에 넣지 않음 | MySQL 8 (VIEW, 재귀 CTE, 윈도 함수) |

## 1. 문제 정의

넷플릭스는 나라마다 다른 콘텐츠를 공급합니다. 어떤 나라는 영화가 대부분이고, 어떤 나라는 시리즈가 대부분이며, 장르도 한두 개에 몰려 있는 나라와 고르게 퍼진 나라가 있습니다. 공급 구조가 다르면 같은 마케팅 메시지가 통하지 않을 것이라고 보고, 다음 네 가지를 SQL로 확인했습니다.

1. 연도별 × 국가별로 콘텐츠 구성이 어떻게 바뀌었는가
2. 국가·장르별로 영화(Movie)와 시리즈(TV Show) 비중이 어떻게 다른가, 시리즈는 몇 시즌까지 가는가
3. 국가별 장르 포트폴리오는 어떤가, 특정 장르에 몰려 있는가
4. 전년 대비 급변한 연도·국가·장르가 있는가 (원인은 단정하지 않고 "변화가 관측된다" 수준으로만 해석)

그리고 결과를 바탕으로 국가 유형별, 특히 한국에 맞는 마케팅 방향을 제안했습니다.

## 2. 데이터와 접근

**데이터:** Kaggle "Netflix Movies and TV Shows" (`netflix_titles.csv`). 작품 한 줄에 유형(type), 제작 국가(country), 넷플릭스 추가일(date_added), 출시 연도, 러닝타임/시즌 수(duration), 장르(listed_in) 등이 들어 있습니다. 국가와 장르는 `"United States, India"`처럼 쉼표로 여러 값이 한 칸에 들어 있습니다.

**파이프라인:** raw 테이블 → 정제 VIEW → 국가·장르 분해 → 매트릭스 → 분석

| 단계 | 객체 | 한 일 | 사용 기법 |
|---|---|---|---|
| 원본 적재 | `raw_titles` | CSV를 손대지 않고 그대로 보관. 모든 컬럼을 문자열 중심으로 받고, 타입 변환은 뒤 단계로 미룸 | `LOAD DATA INFILE` (`secure_file_priv` 폴더 사용) |
| 1차 정제 | `v_titles_clean` | 앞뒤 공백 제거, 빈 문자열을 NULL로 통일 | `TRIM`, `NULLIF` |
| 2차 정제 | `v_titles_features` | 추가일을 날짜로 바꿔 연·월 파생, duration을 영화는 분(`duration_min`), 시리즈는 시즌 수(`seasons`)로 분리 | `STR_TO_DATE`, `CASE WHEN` + `REGEXP`, `SUBSTRING_INDEX`, `CAST` |
| 국가 분해 | `v_title_country` | 쉼표로 묶인 국가를 `show_id × country` 행으로 펼침 | `WITH RECURSIVE` (첫 값을 떼고 나머지 문자열로 재귀), `INSTR`, `SUBSTRING_INDEX` |
| 장르 분해 | `v_title_genre` | 같은 방식으로 `show_id × genre` 행으로 펼침 | `WITH RECURSIVE` |
| 매트릭스 | `v_matrix_country_genre_year` | 국가 × 장르 × 추가 연도 × 유형별 작품 수 | `JOIN` + `COUNT(DISTINCT show_id)` |
| 분석 | `sql/03_analysis_*.sql` | 네 가지 질문별 집계 | CTE, 비율 계산(`ROUND(100 * cnt / total)`), `LAG() OVER (PARTITION BY ...)`로 전년 대비 증감 |

원본은 테이블 하나로 두고 정제·분해는 전부 VIEW로 만들어, 정제 규칙을 고쳐도 원본을 다시 적재할 필요가 없게 했습니다. 국가·장르를 분해한 뒤 JOIN하면 한 작품이 여러 행으로 늘어나므로, 작품 수는 항상 `COUNT(DISTINCT show_id)`로 셌습니다.

## 3. 결과

아래 수치는 세 명의 분석을 합친 팀 최종 결과입니다. 국가는 제작국 기준입니다.

**분석 대상 상위 10개국 콘텐츠 수**

| 국가 | 콘텐츠 수 |
|---|---:|
| United States | 3,676 |
| India | 1,046 |
| United Kingdom | 803 |
| Canada | 445 |
| France | 392 |
| Japan | 318 |
| South Korea | 231 |
| Spain | 230 |
| Germany | 224 |
| Mexico | 169 |

**형태(Movie vs TV Show) 구조**
- Movie 중심: 미국·인도·프랑스·독일·영국·캐나다·멕시코
- TV Show 중심: 일본·한국
- 한국은 Movie 61편 / TV Show 170편으로, TV Show가 약 74%입니다.

**장르 집중도 (Top 장르가 그 나라 장르 구성에서 차지하는 비중)**

| 국가 | Top 장르 비중 |
|---|---:|
| India | 30.81% |
| South Korea | 24.05% |
| France | 22.60% |
| Japan | 20.60% |
| United States | 12.32% |
| Canada | 10.72% |

인도·한국은 대표 장르 한 축에 몰려 있고, 미국·캐나다는 장르가 넓게 퍼진 다장르 구조입니다.

**한국 마케팅 전략 제안**
- **시즌 중심 몰입 캠페인:** 시리즈 비중이 높은 만큼 영화 단위가 아니라 시즌 단위로 묶어 알리기
- **정주행 큐레이션:** 한 번 들어오면 끝까지 보게 하는 연속 시청 동선
- **1시즌 완결 입문작 추천:** 한국 TV Show는 1시즌 작품이 많아, "1시즌 완결·부담 없는 입문작"으로 진입 장벽 낮추기
- **감정선 클립:** 로맨틱 TV Shows가 상위 장르인 점을 살려, 줄거리 요약 대신 감정 장면 위주의 15~30초 클립으로 1화 진입 유도

## 4. 레포 구조

```
netflix-country-content-sql/
├── README.md
├── .gitignore                          # *.csv 등 제외 (원본 데이터는 올리지 않음)
└── sql/
    ├── 01_load.sql                     # DB·원본 테이블 생성, CSV 적재
    ├── 02_clean_views.sql              # 정제 VIEW, 국가·장르 분해 VIEW, 매트릭스 VIEW, 품질 점검
    ├── 03_analysis_1_year_country.sql  # 분석 1. 연도별 × 국가별 구성 변화
    ├── 03_analysis_2_type.sql          # 분석 2. Movie vs TV Show, 시즌 수 분포
    ├── 03_analysis_3_country_genre.sql # 분석 3. 국가 × 장르 포트폴리오, 집중도
    └── 03_analysis_4_turning_point.sql # 분석 4. 전년 대비 급변 연도·국가·장르
```

각 쿼리 위에는 노션 작업 기록에 적어 둔 목적을 한국어 주석으로 달았습니다.

## 5. 실행 방법

1. Kaggle [Netflix Movies and TV Shows](https://www.kaggle.com/datasets/shivamb/netflix-shows)에서 `netflix_titles.csv`를 받습니다.
2. MySQL이 파일 적재를 허용하는 폴더를 확인하고, 그 폴더에 CSV를 넣습니다.
   ```sql
   SHOW VARIABLES LIKE 'secure_file_priv';
   ```
   Windows 기본값은 `C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/`입니다. 다르면 `01_load.sql`의 경로를 바꿉니다.
3. 파일 번호 순서대로 실행합니다.
   ```
   sql/01_load.sql → sql/02_clean_views.sql → sql/03_analysis_1 ~ 4
   ```
   (MySQL Workbench에서 열어 실행하거나, `mysql -u <사용자> -p < sql/01_load.sql` 식으로 실행)

## 6. 한계

- **공급 데이터일 뿐입니다.** 넷플릭스에 어떤 작품이 올라와 있는지만 알 수 있고, 시청 시간·인기·매출 데이터는 없습니다. 그래서 마케팅 전략은 "이런 공급 구조라면 이렇게 해 볼 만하다"는 가설입니다.
- **국가는 제작국 기준입니다.** 그 나라 시청자가 보는 콘텐츠가 아니라 그 나라가 만든 콘텐츠이고, 공동 제작 작품은 여러 나라에 중복으로 잡힙니다.
- **스터디 규모의 짧은 프로젝트입니다.** 통계적 검정 없이 집계와 비율 비교만 했습니다.
- **마케팅 전략은 실행·검증되지 않았습니다.** 제안한 지표(클립 클릭률, 1화→2화 전환율, 완주율 등)로 실제 효과를 확인한 적은 없습니다.
