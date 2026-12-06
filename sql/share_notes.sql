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

-- Add a friend (after inviting them in Authentication > Users > Invite user):
-- insert into public.friends (email) values ('friend@example.com');
-- Remove a friend:
-- delete from public.friends where email = 'friend@example.com';
