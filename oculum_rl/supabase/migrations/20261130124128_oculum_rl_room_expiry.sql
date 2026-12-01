-- The VTT and RL share the authenticated room transport. Only rooms explicitly
-- created by the RL lobby receive a lease and can be reclaimed by this job.
create table oculum_private.oculum_rl_room_leases (
  lobby_code text primary key check (lobby_code ~ '^[A-Z0-9_-]{4,32}$'),
  room_id uuid not null unique references public.oculum_rooms(id) on delete cascade,
  last_activity timestamptz not null default clock_timestamp()
);

alter table oculum_private.oculum_rl_room_leases enable row level security;
revoke all on oculum_private.oculum_rl_room_leases from public, anon, authenticated;
create index oculum_rl_room_leases_expiry_idx
  on oculum_private.oculum_rl_room_leases (last_activity);

create function oculum_private.open_oculum_rl_room(
  p_code text, p_name text, p_as_master boolean, p_password text
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_code text := upper(btrim(p_code));
  v_room uuid;
  v_internal text;
  v_activity timestamptz;
  v_result jsonb;
  v_cutoff timestamptz := clock_timestamp() - interval '3 hours';
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if v_code is null or v_code !~ '^[A-Z0-9_-]{4,32}$' then
    raise exception 'Invalid RL room code' using errcode = '22023';
  end if;
  -- A logical lobby code can be created, reclaimed or rejoined once at a time.
  perform pg_advisory_xact_lock(hashtextextended('oculum_rl:' || v_code, 0));
  select lease.room_id, rooms.code, lease.last_activity
    into v_room, v_internal, v_activity
    from oculum_private.oculum_rl_room_leases as lease
    join public.oculum_rooms as rooms on rooms.id = lease.room_id
    where lease.lobby_code = v_code
    for update of lease;

  if v_room is not null and v_activity <= v_cutoff and not exists (
    select 1 from public.oculum_room_sessions as sessions
    join public.oculum_room_members as members
      on members.room_id = sessions.room_id and members.user_id = sessions.user_id
    where sessions.room_id = v_room and sessions.touched_at > v_cutoff
      and members.status = 'approved'
  ) then
    if not coalesce(p_as_master, false) then
      raise exception 'Stanza Oculum RL scaduta' using errcode = 'P0002';
    end if;
    delete from public.oculum_rooms where id = v_room;
    v_room := null;
    v_internal := null;
  end if;

  if v_room is not null then
    v_result := oculum_private.oculum_open_room_with_password(
      v_internal, p_name, false, p_password
    );
    if v_result ->> 'status' = 'approved' then
      update oculum_private.oculum_rl_room_leases
        set last_activity = clock_timestamp()
        where room_id = v_room;
    end if;
    return v_result || jsonb_build_object('rlManaged', true);
  end if;

  -- Preserve old authenticated RL games that already have a checkpoint.
  -- They used the shared VTT room family and are never selected by the job.
  if exists (
    select 1 from public.oculum_rooms as rooms
    join oculum_private.oculum_rl_checkpoints as checkpoints on checkpoints.room_id = rooms.id
    where rooms.code = v_code
  ) then
    return oculum_private.oculum_open_room_with_password(
      v_code, p_name, false, p_password
    ) || jsonb_build_object('rlManaged', false);
  end if;

  if not coalesce(p_as_master, false) then
    raise exception 'Stanza Oculum RL non trovata' using errcode = 'P0002';
  end if;
  v_internal := 'RLX_' || replace(gen_random_uuid()::text, '-', '');
  v_result := oculum_private.oculum_open_room_with_password(
    v_internal, p_name, true, p_password
  );
  insert into oculum_private.oculum_rl_room_leases (lobby_code, room_id)
    values (v_code, (v_result ->> 'roomId')::uuid);
  return v_result || jsonb_build_object('rlManaged', true);
end;
$$;

create function oculum_private.touch_oculum_rl_room(
  p_room uuid, p_session text, p_presence jsonb
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_last timestamptz;
  v_cutoff timestamptz := clock_timestamp() - interval '3 hours';
begin
  if auth.uid() is null then
    raise exception 'Approved room membership required' using errcode = '42501';
  end if;
  select last_activity into v_last from oculum_private.oculum_rl_room_leases
    where room_id = p_room for update;
  if v_last is null then
    raise exception 'Stanza Oculum RL scaduta' using errcode = 'P0002';
  end if;
  if not oculum_private.is_room_member(p_room) then
    raise exception 'Approved room membership required' using errcode = '42501';
  end if;
  if v_last <= v_cutoff and not exists (
    select 1 from public.oculum_room_sessions as sessions
    join public.oculum_room_members as members
      on members.room_id = sessions.room_id and members.user_id = sessions.user_id
    where sessions.room_id = p_room and sessions.touched_at > v_cutoff
      and members.status = 'approved'
  ) then
    raise exception 'Stanza Oculum RL scaduta' using errcode = 'P0002';
  end if;
  perform oculum_private.oculum_touch_room_session(
    p_room, p_session, jsonb_build_object('playerName', left(p_presence ->> 'playerName', 100))
  );
  update oculum_private.oculum_rl_room_leases
    set last_activity = clock_timestamp() where room_id = p_room;
end;
$$;

create function oculum_private.prune_oculum_rl_rooms()
returns integer
language plpgsql security invoker set search_path = '' as $$
declare
  v_cutoff timestamptz := clock_timestamp() - interval '3 hours';
  v_deleted integer;
begin
  with expired as materialized (
    select lease.room_id
    from oculum_private.oculum_rl_room_leases as lease
    where lease.last_activity <= v_cutoff and not exists (
      select 1 from public.oculum_room_sessions as sessions
      join public.oculum_room_members as members
        on members.room_id = sessions.room_id and members.user_id = sessions.user_id
      where sessions.room_id = lease.room_id and sessions.touched_at > v_cutoff
        and members.status = 'approved'
    )
    order by lease.last_activity
    limit 100
    for update of lease skip locked
  )
  delete from public.oculum_rooms as rooms using expired
    where rooms.id = expired.room_id;
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

create function public.oculum_rl_open_room(
  p_code text, p_name text, p_as_master boolean, p_password text default null
) returns jsonb language sql security invoker set search_path = '' as $$
  select oculum_private.open_oculum_rl_room(p_code, p_name, p_as_master, p_password);
$$;

create function public.oculum_rl_touch_room(
  p_room uuid, p_session text, p_presence jsonb
) returns void language sql security invoker set search_path = '' as $$
  select oculum_private.touch_oculum_rl_room(p_room, p_session, p_presence);
$$;

revoke all on function
  oculum_private.open_oculum_rl_room(text, text, boolean, text),
  oculum_private.touch_oculum_rl_room(uuid, text, jsonb),
  oculum_private.prune_oculum_rl_rooms(),
  public.oculum_rl_open_room(text, text, boolean, text),
  public.oculum_rl_touch_room(uuid, text, jsonb)
  from public, anon, authenticated;
grant execute on function
  oculum_private.open_oculum_rl_room(text, text, boolean, text),
  oculum_private.touch_oculum_rl_room(uuid, text, jsonb),
  public.oculum_rl_open_room(text, text, boolean, text),
  public.oculum_rl_touch_room(uuid, text, jsonb)
  to authenticated;

create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule(
  'oculum-rl-expire-rooms',
  '* * * * *',
  'select oculum_private.prune_oculum_rl_rooms()'
);
