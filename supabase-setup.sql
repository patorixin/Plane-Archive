-- Run once in the SQL Editor of a new Supabase project.
create table if not exists public.archive_records (
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  record_id text not null check (length(record_id) between 1 and 200),
  version bigint not null check (version >= 0),
  payload jsonb not null,
  primary key(user_id,record_id),
  check (payload->>'id' = record_id),
  check ((payload->>'updatedAt')::bigint = version)
);
alter table public.archive_records enable row level security;
revoke all on public.archive_records from anon, authenticated;
grant select, insert, update on public.archive_records to authenticated;
drop policy if exists archive_select on public.archive_records;
create policy archive_select on public.archive_records for select to authenticated using (user_id=auth.uid());
drop policy if exists archive_insert on public.archive_records;
create policy archive_insert on public.archive_records for insert to authenticated with check (user_id=auth.uid());
drop policy if exists archive_update on public.archive_records;
create policy archive_update on public.archive_records for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());
create or replace function public.merge_archive_records(entries jsonb) returns void
language sql security invoker set search_path = '' as $$
  insert into public.archive_records as a (user_id,record_id,version,payload)
  select auth.uid(), x.record_id,x.version,x.payload
  from jsonb_to_recordset(entries) as x(record_id text,version bigint,payload jsonb)
  on conflict (user_id,record_id) do update set version=excluded.version,payload=excluded.payload
    where excluded.version > a.version;
$$;
revoke all on function public.merge_archive_records(jsonb) from public, anon;
grant execute on function public.merge_archive_records(jsonb) to authenticated;
