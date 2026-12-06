-- PART 2 (run only after Part 1 showed your email as owner).
-- Friends sign up themselves; you approve them in the app. Nobody sees anything until approved.

create or replace function public.is_owner() returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.access where email = lower(auth.jwt() ->> 'email') and role = 'owner') $$;
create or replace function public.is_friend() returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.access where email = lower(auth.jwt() ->> 'email') and role = 'friend') $$;

-- remove the first version's list and rules (they are replaced below)
drop table if exists public.friends cascade;
drop policy if exists "friends: no access to state" on public.state;
drop policy if exists "friends: notes read shared only" on public.notes;
drop policy if exists "friends: no note inserts" on public.notes;
drop policy if exists "friends: no note edits" on public.notes;
drop policy if exists "friends: no note deletes" on public.notes;
drop policy if exists "friends: no file uploads" on storage.objects;
drop policy if exists "friends: no file edits" on storage.objects;
drop policy if exists "friends: no file deletes" on storage.objects;

-- access list: anyone can ask for access (as pending), only you can approve, block or remove
drop policy if exists "access: see own or owner sees all" on public.access;
create policy "access: see own or owner sees all" on public.access for select to authenticated
  using (email = lower(auth.jwt() ->> 'email') or public.is_owner());
drop policy if exists "access: sign up as pending" on public.access;
create policy "access: sign up as pending" on public.access for insert to authenticated
  with check (email = lower(auth.jwt() ->> 'email') and role = 'pending');
drop policy if exists "access: owner updates" on public.access;
create policy "access: owner updates" on public.access for update to authenticated
  using (public.is_owner()) with check (public.is_owner());
drop policy if exists "access: owner deletes" on public.access;
create policy "access: owner deletes" on public.access for delete to authenticated using (public.is_owner());

-- approved friends can read notes you marked shared, and open those files
drop policy if exists "friends read shared notes" on public.notes;
create policy "friends read shared notes" on public.notes for select to authenticated
  using (shared = true and public.is_friend());
drop policy if exists "friends read shared files" on storage.objects;
create policy "friends read shared files" on storage.objects for select to authenticated
  using (bucket_id = 'notes' and public.is_friend()
         and exists (select 1 from public.notes n where n.path = storage.objects.name and n.shared = true));

-- hard limits (restrictive: they apply on top of every other rule)
drop policy if exists "only owner: state" on public.state;
create policy "only owner: state" on public.state as restrictive for all to authenticated
  using (public.is_owner()) with check (public.is_owner());

drop policy if exists "notes: owner or friend reads shared" on public.notes;
create policy "notes: owner or friend reads shared" on public.notes as restrictive for select to authenticated
  using (public.is_owner() or (public.is_friend() and shared = true));
drop policy if exists "notes: only owner inserts" on public.notes;
create policy "notes: only owner inserts" on public.notes as restrictive for insert to authenticated with check (public.is_owner());
drop policy if exists "notes: only owner edits" on public.notes;
create policy "notes: only owner edits" on public.notes as restrictive for update to authenticated using (public.is_owner()) with check (public.is_owner());
drop policy if exists "notes: only owner deletes" on public.notes;
create policy "notes: only owner deletes" on public.notes as restrictive for delete to authenticated using (public.is_owner());

drop policy if exists "files: owner or friend reads" on storage.objects;
create policy "files: owner or friend reads" on storage.objects as restrictive for select to authenticated
  using (bucket_id <> 'notes' or public.is_owner() or public.is_friend());
drop policy if exists "files: only owner uploads" on storage.objects;
create policy "files: only owner uploads" on storage.objects as restrictive for insert to authenticated
  with check (bucket_id <> 'notes' or public.is_owner());
drop policy if exists "files: only owner edits" on storage.objects;
create policy "files: only owner edits" on storage.objects as restrictive for update to authenticated
  using (bucket_id <> 'notes' or public.is_owner()) with check (bucket_id <> 'notes' or public.is_owner());
drop policy if exists "files: only owner deletes" on storage.objects;
create policy "files: only owner deletes" on storage.objects as restrictive for delete to authenticated
  using (bucket_id <> 'notes' or public.is_owner());
