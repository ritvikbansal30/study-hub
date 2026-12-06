-- Study Hub: share notes with friends (read only). Run once in Supabase > SQL Editor.
-- This only ADDS rules. Your existing owner rules stay as they are.

-- 1. Which notes are shared. Nothing is shared until you switch it on in the app.
alter table public.notes add column if not exists shared boolean not null default false;

-- 2. Friends allowlist. Only these emails get the read-only view.
create table if not exists public.friends (email text primary key);
alter table public.friends enable row level security;
drop policy if exists "friend sees own row" on public.friends;
create policy "friend sees own row" on public.friends for select to authenticated
  using (lower(email) = lower(auth.jwt() ->> 'email'));

-- 3. Friends can read only notes marked shared. They cannot write anything.
drop policy if exists "friends read shared notes" on public.notes;
create policy "friends read shared notes" on public.notes for select to authenticated
  using (shared = true and exists (select 1 from public.friends f where lower(f.email) = lower(auth.jwt() ->> 'email')));

-- 4. Friends can open files (via signed links) only for shared notes.
drop policy if exists "friends read shared files" on storage.objects;
create policy "friends read shared files" on storage.objects for select to authenticated
  using (bucket_id = 'notes' and exists (
    select 1 from public.notes n
    join public.friends f on lower(f.email) = lower(auth.jwt() ->> 'email')
    where n.path = storage.objects.name and n.shared = true));

-- 5. Hard limits for friends. These are RESTRICTIVE rules: they apply on top of every other rule,
--    so even if an older rule is loose, a friend still cannot write anything or read your private data.
create or replace function public.is_friend() returns boolean
  language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.friends where lower(email) = lower(auth.jwt() ->> 'email')) $$;

drop policy if exists "friends: no access to state" on public.state;
create policy "friends: no access to state" on public.state as restrictive for all to authenticated
  using (not public.is_friend()) with check (not public.is_friend());

drop policy if exists "friends: notes read shared only" on public.notes;
create policy "friends: notes read shared only" on public.notes as restrictive for select to authenticated
  using (not public.is_friend() or shared = true);
drop policy if exists "friends: no note inserts" on public.notes;
create policy "friends: no note inserts" on public.notes as restrictive for insert to authenticated with check (not public.is_friend());
drop policy if exists "friends: no note edits" on public.notes;
create policy "friends: no note edits" on public.notes as restrictive for update to authenticated using (not public.is_friend()) with check (not public.is_friend());
drop policy if exists "friends: no note deletes" on public.notes;
create policy "friends: no note deletes" on public.notes as restrictive for delete to authenticated using (not public.is_friend());

drop policy if exists "friends: no file uploads" on storage.objects;
create policy "friends: no file uploads" on storage.objects as restrictive for insert to authenticated with check (not public.is_friend());
drop policy if exists "friends: no file edits" on storage.objects;
create policy "friends: no file edits" on storage.objects as restrictive for update to authenticated using (not public.is_friend()) with check (not public.is_friend());
drop policy if exists "friends: no file deletes" on storage.objects;
create policy "friends: no file deletes" on storage.objects as restrictive for delete to authenticated using (not public.is_friend());

-- Add a friend (after inviting them in Authentication > Users > Invite user):
-- insert into public.friends (email) values ('friend@example.com');
-- Remove a friend:
-- delete from public.friends where email = 'friend@example.com';
