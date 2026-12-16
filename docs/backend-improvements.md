# DONT 백엔드 후속 개선

팀 프로젝트 종료 후 개인 포크에서 정리한 두 개선 사례다. 팀 원본 및 운영 환경에는 반영하지 않았다.

## 소비 설명이 첫 재분석 입력에 반영되도록 변경

기존에는 Spring이 소비 설명을 저장한 트랜잭션을 커밋하기 전에 Python에 재분석을 요청했다. Spring에서는 새 설명이 보였지만, 별도 PostgreSQL 연결을 사용한 Python에서는 보이지 않았다.

[ConsumptionReportService](../backend/src/main/java/com/ssafy/edu/awesomeproject/domain/fin/consumption/service/ConsumptionReportService.java)에서 설명 저장과 재분석을 두 트랜잭션으로 나눴다. 첫 트랜잭션 커밋 후에만 재분석을 실행한다.

| 검증 항목 | 기존 코드 | 개선 코드 |
| --- | --- | --- |
| 등록 직후 첫 재분석 입력에 포함된 새 설명 | 0건 | 1건 |
| 재분석 단계 예외 발생 | 비교하지 않음 | 앞서 저장한 설명과 기존 최신 리포트 유지 |

팀 코드 `342a939` 기반 복사본에서 PostgreSQL 16과 Python 분석 입력 구성 코드를 연결해 확인했다. 외부 LLM, 실제 HTTP 왕복 및 자동 재시도는 검증 범위가 아니다.

## 답글 더보기 조회 비용 개선

[CommentService](../backend/src/main/java/com/ssafy/edu/awesomeproject/domain/community/service/CommentService.java)는 게시글 전체 댓글을 Java에서 훑는 대신 DB에서 대상 답글 페이지만 선택하고, 반환하는 답글의 좋아요를 한 쿼리로 집계한다. 최상위 댓글 ID와 깊이를 저장하며 직접 부모 정보는 유지한다.

[스키마 변경 SQL](../backend/src/main/resources/sql/community_reply_pagination.sql)은 기존 답글의 최상위 댓글 ID와 깊이를 채우고, 노출 가능한 댓글에 부분 인덱스를 추가한다. 이 프로젝트는 자동 DDL을 사용하지 않으므로 개선 브랜치를 실행하기 전에 테스트 DB에 수동 적용해야 한다.

| 댓글 50,100개 게시글, 답글 10개 요청 | 기존 | DB 페이지 조회 + 일괄 집계 | 부분 인덱스 추가 |
| --- | ---: | ---: | ---: |
| Java로 반환한 댓글 데이터 행 | 50,100 | 10 | 10 |
| 요청당 좋아요 집계 SQL | 500 | 1 | 1 |
| API 응답 p95 | 821.10 ms | 27.44 ms | 21.21 ms |

팀 코드 `342a939`와 개선안을 같은 로컬 PostgreSQL·Redis의 합성 데이터에서 비교한 결과다. 대상 답글 묶음은 500개이고 목표 부하는 6 RPS였다. p95는 구현별 두 측정의 p95 평균이다. 워밍업을 제외한 전체 실험 1,457요청에서 응답 검증 실패는 0건이었다. 댓글 행 수에는 공통 원댓글 확인 1행을 제외했다.

- [k6 요약 CSV](evidence/reply-k6-summary.csv)
- [부분 인덱스 적용 전 실행 계획](evidence/reply-plan-before.json) / [적용 후](evidence/reply-plan-after.json)

성능 수치는 비교 모드를 갖춘 검증용 복사본에서 측정했다. 이 브랜치에서는 비교 모드를 제거하고 개선 경로를 적용했다. 운영 처리량이나 모든 댓글 분포의 개선을 뜻하지 않는다. 삭제된 부모의 하위 답글 노출 정책과 운영 DB 마이그레이션은 별도 검증이 필요하므로 운영 배포용 브랜치로 사용하지 않는다.
