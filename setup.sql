-- あしあと：Supabase の初期設定
-- Supabase の「SQL Editor」にこのファイルの中身を全部貼り付けて「Run」を押してください。
-- 何度実行しても壊れないように書いてあります。

-- ふたりのスペース（招待コードつき）
create table if not exists public.spaces (
  id uuid primary key default gen_random_uuid(),
  code text unique not null,
  created_by uuid not null default auth.uid() references auth.users on delete cascade,
  created_at timestamptz not null default now()
);

-- スペースのメンバー（最大ふたり）
create table if not exists public.members (
  space_id uuid not null references public.spaces on delete cascade,
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  name text not null default '',
  joined_at timestamptz not null default now(),
  primary key (space_id, user_id)
);

-- 記念日・思い出・都道府県・やりたいこと などのデータ
create table if not exists public.items (
  space_id uuid not null references public.spaces on delete cascade,
  k text not null,
  type text not null,
  data jsonb not null,
  by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  primary key (space_id, k)
);

alter table public.spaces enable row level security;
alter table public.members enable row level security;
alter table public.items enable row level security;

-- ログイン中の人がそのスペースのメンバーかどうか
create or replace function public.is_member(s uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.members m where m.space_id = s and m.user_id = (select auth.uid()));
$$;

drop policy if exists "members can read space" on public.spaces;
create policy "members can read space" on public.spaces
  for select to authenticated using (public.is_member(id));

drop policy if exists "members can read members" on public.members;
create policy "members can read members" on public.members
  for select to authenticated using (public.is_member(space_id));

drop policy if exists "update own name" on public.members;
create policy "update own name" on public.members
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

drop policy if exists "members use items" on public.items;
create policy "members use items" on public.items
  for all to authenticated using (public.is_member(space_id)) with check (public.is_member(space_id));

-- スペースを作る（招待コードを返す）
create or replace function public.create_space(p_name text)
returns table (id uuid, code text) language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
  v_code text;
  alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  loop
    v_code := '';
    for i in 1..6 loop
      v_code := v_code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    exit when not exists (select 1 from public.spaces s where s.code = v_code);
  end loop;
  insert into public.spaces (code, created_by) values (v_code, auth.uid()) returning spaces.id into v_id;
  insert into public.members (space_id, user_id, name) values (v_id, auth.uid(), coalesce(p_name, ''));
  return query select v_id, v_code;
end;
$$;

-- 招待コードで参加する（ふたりまで）
create or replace function public.join_space(p_code text, p_name text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  select s.id into v_id from public.spaces s where s.code = upper(trim(p_code));
  if v_id is null then raise exception 'code not found'; end if;
  if exists (select 1 from public.members m where m.space_id = v_id and m.user_id = auth.uid()) then
    return v_id;
  end if;
  if (select count(*) from public.members m where m.space_id = v_id) >= 2 then
    raise exception 'space is full';
  end if;
  insert into public.members (space_id, user_id, name) values (v_id, auth.uid(), coalesce(p_name, ''));
  return v_id;
end;
$$;

revoke all on function public.create_space(text) from public, anon;
revoke all on function public.join_space(text, text) from public, anon;
grant execute on function public.create_space(text) to authenticated;
grant execute on function public.join_space(text, text) to authenticated;

-- 写真の置き場所（非公開）
insert into storage.buckets (id, name, public) values ('photos', 'photos', false)
on conflict (id) do nothing;

drop policy if exists "photos read" on storage.objects;
create policy "photos read" on storage.objects for select to authenticated
  using (bucket_id = 'photos' and public.is_member(((storage.foldername(name))[1])::uuid));

drop policy if exists "photos add" on storage.objects;
create policy "photos add" on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and public.is_member(((storage.foldername(name))[1])::uuid));

drop policy if exists "photos remove" on storage.objects;
create policy "photos remove" on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and public.is_member(((storage.foldername(name))[1])::uuid));

-- 相手の変更がすぐ届くようにする
do $$
begin
  alter publication supabase_realtime add table public.items;
exception when duplicate_object then null;
end $$;
