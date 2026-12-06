-- PART 1 (run first). Creates the access list and marks YOU as the owner.
create table if not exists public.access (
  email text primary key,
  role text not null default 'pending' check (role in ('owner','friend','pending','blocked')),
  created_at timestamptz default now()
);
alter table public.access enable row level security;

-- carry over friends added earlier, if any
do $$ begin
  if to_regclass('public.friends') is not null then
    insert into public.access (email, role) select lower(email), 'friend' from public.friends on conflict (email) do nothing;
  end if;
end $$;

-- mark the account that owns your Study Hub data as the owner
insert into public.access (email, role)
select lower(u.email), 'owner' from auth.users u
where u.id in (select user_id from public.state)
on conflict (email) do update set role = 'owner';

-- CHECK: this must show exactly ONE row with role = owner, and it must be your email.
select * from public.access order by role;
