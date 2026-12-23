-- =============================================================================
-- KINGrpg 온라인 접속자(presence) 동기화 — Supabase SQL Editor 에서 한 번 실행
-- =============================================================================
-- 실제 접속 중인 플레이어만 마을(Town) · 사냥터(HuntingGround)에 표시되게 합니다.
-- (가짜 AI 모험가 없음)
--
-- 사용할 RPC 3종:
--   kingrpg_upsert_presence(p_account, p_char_data, p_map_id, p_pos_x, p_pos_y, p_pk_status)
--   kingrpg_get_online_players(p_map_id, p_account)  -- 15초 이내 + 같은 맵 + 자기 자신 제외
--   kingrpg_remove_presence(p_account)               -- 로그아웃 / 앱 종료 시
--
-- 클라이언트(scripts/CloudSave.gd)는 이 RPC 가 아직 없으면 404 를 조용히 무시하고
-- 아무 것도 표시하지 않습니다. (오류 팝업 없음)
--
-- 참고(2026-12-23, v0.12): 0.1초 실시간 이동 · 채팅 · PK · presence 는 Supabase Realtime
-- 공개 채널(realtime:kingrpg:<map_id>, publishable key)의 broadcast/presence 를 쓰므로
-- 이 SQL 외에 Realtime 추가 설정이 필요 없습니다. 이 RPC 들은 HTTP 폴백(1.5초 폴링)과
-- 실시간 연결 중 10초 백업 업서트에 계속 쓰입니다.
-- =============================================================================

create table if not exists public.kingrpg_presence (
  account_id text primary key,
  map_id text not null default 'town',
  pos_x double precision not null default 0,
  pos_y double precision not null default 0,
  char_data jsonb not null default '{}'::jsonb,
  pk_status text not null default 'normal',
  updated_at timestamptz not null default now()
);

create index if not exists kingrpg_presence_map_updated_idx
  on public.kingrpg_presence (map_id, updated_at desc);

-- RPC(security definer) 로만 접근하고 테이블 직접 권한은 클라이언트에 주지 않습니다.
alter table public.kingrpg_presence enable row level security;
revoke all on table public.kingrpg_presence from anon, authenticated;

-- -----------------------------------------------------------------------------
-- 내 접속 위치 · 캐릭터 정보 업서트
-- -----------------------------------------------------------------------------
create or replace function public.kingrpg_upsert_presence(
  p_account text,
  p_char_data jsonb,
  p_map_id text,
  p_pos_x double precision,
  p_pos_y double precision,
  p_pk_status text default 'normal'
) returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_account is null or length(btrim(p_account)) = 0 then
    return;
  end if;

  insert into public.kingrpg_presence (account_id, map_id, pos_x, pos_y, char_data, pk_status, updated_at)
  values (
    btrim(p_account),
    coalesce(nullif(btrim(p_map_id), ''), 'town'),
    coalesce(p_pos_x, 0),
    coalesce(p_pos_y, 0),
    coalesce(p_char_data, '{}'::jsonb),
    case when p_pk_status in ('red', 'brown') then p_pk_status else 'normal' end,
    now()
  )
  on conflict (account_id) do update set
    map_id = excluded.map_id,
    pos_x = excluded.pos_x,
    pos_y = excluded.pos_y,
    char_data = excluded.char_data,
    pk_status = excluded.pk_status,
    updated_at = now();
end;
$$;

-- -----------------------------------------------------------------------------
-- 같은 맵의 온라인 플레이어 조회 — 최근 15초 이내 + 자기 자신 제외
-- -----------------------------------------------------------------------------
create or replace function public.kingrpg_get_online_players(
  p_map_id text,
  p_account text default ''
) returns table (
  account_id text,
  map_id text,
  pos_x double precision,
  pos_y double precision,
  char_data jsonb,
  pk_status text,
  updated_at timestamptz
)
language sql
security definer
set search_path = public
stable
as $$
  select p.account_id, p.map_id, p.pos_x, p.pos_y, p.char_data, p.pk_status, p.updated_at
  from public.kingrpg_presence p
  where p.map_id = coalesce(nullif(btrim(p_map_id), ''), 'town')
    and p.account_id <> coalesce(p_account, '')
    and p.updated_at >= now() - interval '15 seconds'
  order by p.updated_at desc
  limit 100;
$$;

-- -----------------------------------------------------------------------------
-- 접속 종료 — 내 행 삭제
-- -----------------------------------------------------------------------------
create or replace function public.kingrpg_remove_presence(p_account text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.kingrpg_presence
  where account_id = btrim(coalesce(p_account, ''));
end;
$$;

-- -----------------------------------------------------------------------------
-- 실행 권한 (앱은 publishable key = anon 역할로 호출합니다)
-- -----------------------------------------------------------------------------
grant execute on function public.kingrpg_upsert_presence(text, jsonb, text, double precision, double precision, text) to anon, authenticated;
grant execute on function public.kingrpg_get_online_players(text, text) to anon, authenticated;
grant execute on function public.kingrpg_remove_presence(text) to anon, authenticated;

-- PostgREST 스키마 캐시를 새로 고쳐 RPC 가 바로 보이게 합니다.
notify pgrst, 'reload schema';
