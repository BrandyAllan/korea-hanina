-- 1. Create the user first in Supabase Dashboard > Authentication > Users.
-- 2. Replace ADMIN_EMAIL_HERE with that user's email, then run this script
--    in Supabase Dashboard > SQL Editor.
-- This assigns the super_admin role; it does not create or set a password.
do $$
declare
  admin_email text := 'brandyratsimbaharison46@gmail.com';
  admin_user_id uuid;
begin
  select id into admin_user_id
  from auth.users
  where lower(email) = lower(admin_email)
  limit 1;

  if admin_user_id is null then
    raise exception 'No Supabase Auth user found for %. Create that user in Authentication > Users first.', admin_email;
  end if;

  insert into public.profiles(id, display_name)
  select admin_user_id, split_part(email, '@', 1)
  from auth.users where id = admin_user_id
  on conflict (id) do nothing;

  insert into public.user_roles(user_id, role)
  values (admin_user_id, 'super_admin')
  on conflict (user_id, role) do nothing;
end $$;
