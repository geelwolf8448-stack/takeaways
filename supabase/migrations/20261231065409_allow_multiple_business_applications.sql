-- Keep pending applications unique per business instead of per owner account.
create unique index if not exists partner_applications_one_pending_business
  on public.partner_applications (
    owner_user_id,
    lower(btrim(restaurant_name)),
    lower(btrim(area)),
    lower(btrim(province))
  )
  where status = 'pending' and owner_user_id is not null;

drop index if exists public.partner_applications_one_pending_owner;
drop index if exists public.partner_applications_one_pending_email;

-- Guest checkout accounts share the authenticated role. Owner access requests
-- still require a permanent account.
drop policy if exists "Guest accounts cannot request restaurant access" on public.restaurant_owner_requests;
create policy "Guest accounts cannot request restaurant access"
  on public.restaurant_owner_requests
  as restrictive
  for insert
  to authenticated
  with check ((select auth.jwt() ->> 'is_anonymous') is distinct from 'true');

-- Coordinate with the auth confirmation trigger so a confirmation arriving
-- between signup and inserting the application is recorded either way.
create or replace function private.set_partner_application_owner_confirmation()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if new.owner_user_id is not null then
    select users.email_confirmed_at
    into new.owner_email_confirmed_at
    from auth.users
    where users.id = new.owner_user_id
      and lower(users.email) = lower(new.owner_email)
    for share;
  end if;
  return new;
end;
$$;

revoke all on function private.set_partner_application_owner_confirmation() from public, anon, authenticated;

drop trigger if exists set_partner_application_owner_confirmation on public.partner_applications;
create trigger set_partner_application_owner_confirmation
before insert on public.partner_applications
for each row execute function private.set_partner_application_owner_confirmation();

create or replace function private.sync_partner_application_email_confirmation()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog
as $$
begin
  if new.email_confirmed_at is not null then
    update public.partner_applications
    set owner_email_confirmed_at = new.email_confirmed_at
    where owner_user_id = new.id
      and lower(owner_email) = lower(new.email)
      and owner_email_confirmed_at is distinct from new.email_confirmed_at;
  end if;
  return new;
end;
$$;
