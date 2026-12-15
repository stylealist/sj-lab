-- ============================================================================
-- 임장 계획 — 임장 날 카카오톡 알림 칸
--
--   대상 DB : sjlab  (개발 = 운영 같은 인스턴스)
--   실행    : DB 담당자. 에이전트는 실행하지 않는다.
--   쓰는 곳 : sj-lab-estate 의 임장 계획 저장, 카카오 감시
--   상태    : 2026-12-15 실행 완료 (재기동 뒤 visit_notify_ready:true 확인)
--
-- ── 왜 필요한가 ────────────────────────────────────────────────────────────
-- 계획을 저장해도 사이트에 들어오지 않으면 그날인 줄 모른다. 목표가 알림과 같은
-- "나와의 채팅" 으로, 가 볼 날 그 시각에 한 번 보낸다. 시각이 없으면 그날 한 번.
--
-- ── 왜 기본값이 꺼짐인가 ───────────────────────────────────────────────────
-- 이미 저장해 둔 계획이 갑자기 쪽지를 보내면 안 된다. 화면에서 켠 계획만
-- notify_kakao = true 가 된다.
--
-- ── 실행하지 않으면 ────────────────────────────────────────────────────────
-- 오류가 아니라 그 줄만 꺼진다. GET /estate/member/kakao/status 가
-- visit_notify_ready:false 로 답하고 임장 계획 창이 카카오 줄을 숨긴다.
-- 계획 저장·목록·목표가 알림은 전혀 영향이 없다. 60초마다 다시 확인하므로
-- 실행하면 재기동 없이 켜진다. 다만 이 칸을 읽는 서버 코드가 먼저 떠 있어야 한다.
--
-- 표 권한은 estate_member_visit_plan.sql 에서 이미 줬다. 칸을 더해도 그 권한이
-- 그대로 따라온다.
-- ============================================================================

alter table member.estate_visit_plan
    add column if not exists notify_kakao boolean not null default false;

alter table member.estate_visit_plan
    add column if not exists kakao_notified_at timestamp;

comment on column member.estate_visit_plan.notify_kakao is
    '임장 날 카카오톡으로 알릴지. 화면에서 켠 계획만 true.';
comment on column member.estate_visit_plan.kakao_notified_at is
    '카카오톡을 보내기로 적어 둔 시각. 비어 있으면 아직 안 보냄. 실패하면 다시 비운다.';
