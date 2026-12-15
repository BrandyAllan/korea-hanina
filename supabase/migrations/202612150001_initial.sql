create extension if not exists pgcrypto;
create type public.order_status as enum ('pending_verification','confirmed','cancelled');
create type public.payment_status as enum ('pending','verified','rejected','refunded');
create type public.payment_operator as enum ('mvola','orange_money');
create type public.reception_mode as enum ('pickup','delivery');

create table public.sale_sessions(
 id date primary key, label text not null, deadline timestamptz not null, pickup_open boolean not null default true,
 delivery_open boolean not null default false, pickup_note text not null, delivery_note text,
 chicken_price_per_gram integer not null default 42 check(chicken_price_per_gram>0), delivery_fee integer not null default 4000 check(delivery_fee>=0),
 deposit_percent integer not null default 50 check(deposit_percent between 1 and 100), is_open boolean not null default true
);
insert into public.sale_sessions(id,label,deadline,pickup_open,delivery_open,pickup_note,delivery_note) values
('2026-12-25','Noël','2026-12-24 12:00:00+03',true,false,'Récupération avant 14 h',null),
('2026-12-31','Réveillon','2026-12-30 12:00:00+03',true,true,'À partir de 14 h','À partir de 14 h'),
('2027-01-01','Nouvel An','2026-12-30 12:00:00+03',true,true,'Avant 14 h','Livraison jusqu’à 14 h');

create table public.profiles(id uuid primary key references auth.users(id) on delete cascade, display_name text not null default '', created_at timestamptz not null default now());
create table public.user_roles(user_id uuid references auth.users(id) on delete cascade, role text not null check(role in ('super_admin','manager','kitchen','pickup','delivery')), primary key(user_id,role));
create or replace function public.has_staff_role(allowed text[]) returns boolean language sql stable security definer set search_path=public as $$ select exists(select 1 from public.user_roles where user_id=auth.uid() and role=any(allowed)) $$;

create table public.customers(id uuid primary key default gen_random_uuid(),first_name text not null,last_name text not null,phone text not null,email text,notification_channel text not null check(notification_channel in ('whatsapp','email')),created_at timestamptz not null default now());
create table public.orders(
 id uuid primary key default gen_random_uuid(),order_number text not null unique,tracking_token text not null unique,
 customer_id uuid not null references public.customers(id),status public.order_status not null default 'pending_verification',
 source text not null default 'website',created_at timestamptz not null default now(), created_by uuid references auth.users(id),
 total_ariary integer not null check(total_ariary>=0), deposit_due_ariary integer not null check(deposit_due_ariary>=0)
);
create table public.order_items(
 id uuid primary key default gen_random_uuid(),order_id uuid not null references public.orders(id) on delete cascade,
 sale_date date not null references public.sale_sessions(id),weight_grams integer not null check(weight_grams>=250),
 reception public.reception_mode not null,address text,landmark text, chicken_price_per_gram integer not null,
 chicken_total_ariary integer not null,delivery_fee_ariary integer not null, total_ariary integer not null,deposit_ariary integer not null,
 production_status text not null default 'to_prepare' check(production_status in ('to_prepare','in_progress','ready')),
 delivery_status text not null default 'not_applicable' check(delivery_status in ('not_applicable','waiting','in_transit','delivered','failed','picked_up')),
 created_at timestamptz not null default now(),check((reception='delivery' and address is not null and length(trim(address))>3) or reception='pickup')
);
create table public.payments(
 id uuid primary key default gen_random_uuid(),order_id uuid not null references public.orders(id),operator public.payment_operator not null,
 sender_phone text not null,reference text not null,amount_ariary integer not null check(amount_ariary>0),status public.payment_status not null default 'pending',
 submitted_at timestamptz not null default now(),verified_by uuid references auth.users(id),verified_at timestamptz,staff_note text,
 unique(operator,reference)
);
alter table public.order_items alter constraint order_items_order_id_fkey deferrable initially deferred;
create index orders_created_idx on public.orders(created_at desc);
create index orders_status_idx on public.orders(status);
create index items_sale_date_idx on public.order_items(sale_date,production_status);
create index payments_status_idx on public.payments(status,submitted_at);

alter table public.sale_sessions enable row level security;alter table public.profiles enable row level security;alter table public.user_roles enable row level security;alter table public.customers enable row level security;alter table public.orders enable row level security;alter table public.order_items enable row level security;alter table public.payments enable row level security;
create policy "public reads campaign dates" on public.sale_sessions for select to anon,authenticated using(true);
create policy "staff manages campaign dates" on public.sale_sessions for all to authenticated using(public.has_staff_role(array['super_admin','manager'])) with check(public.has_staff_role(array['super_admin','manager']));
create policy "staff reads profiles" on public.profiles for select to authenticated using(public.has_staff_role(array['super_admin','manager']));
create policy "staff reads roles" on public.user_roles for select to authenticated using(public.has_staff_role(array['super_admin']));
create policy "staff reads customers" on public.customers for select to authenticated using(public.has_staff_role(array['super_admin','manager','pickup','delivery']));
create policy "staff reads orders" on public.orders for select to authenticated using(public.has_staff_role(array['super_admin','manager','kitchen','pickup','delivery']));
create policy "staff updates orders" on public.orders for update to authenticated using(public.has_staff_role(array['super_admin','manager'])) with check(public.has_staff_role(array['super_admin','manager']));
create policy "staff reads items" on public.order_items for select to authenticated using(public.has_staff_role(array['super_admin','manager','kitchen','pickup','delivery']));
create policy "ops updates items" on public.order_items for update to authenticated using(public.has_staff_role(array['super_admin','manager','kitchen','pickup','delivery'])) with check(public.has_staff_role(array['super_admin','manager','kitchen','pickup','delivery']));
create policy "staff reads payments" on public.payments for select to authenticated using(public.has_staff_role(array['super_admin','manager','pickup','delivery']));
create policy "staff verifies payments" on public.payments for update to authenticated using(public.has_staff_role(array['super_admin','manager'])) with check(public.has_staff_role(array['super_admin','manager']));

create or replace function public.create_public_order(payload jsonb) returns jsonb
language plpgsql security definer set search_path=public,extensions as $$
declare cust jsonb:=payload->'customer'; pay jsonb:=payload->'payment'; line jsonb; cid uuid; oid uuid:=gen_random_uuid(); onum text; token text:=encode(gen_random_bytes(24),'hex'); item_count int:=0; sum_total int:=0; sum_deposit int:=0; session public.sale_sessions%rowtype; wt int; recv public.reception_mode; chicken int; fee int; dep int; total int; op public.payment_operator;
begin
 if jsonb_typeof(payload->'lines')<>'array' or jsonb_array_length(payload->'lines')<1 or jsonb_array_length(payload->'lines')>3 then raise exception 'Panier invalide'; end if;
 if coalesce(length(trim(cust->>'first_name')),0)<1 or coalesce(length(trim(cust->>'last_name')),0)<1 then raise exception 'Nom et prénom obligatoires'; end if;
 if (cust->>'phone') !~ '^(\+?261|0)3[0-9]{8}$' then raise exception 'Numéro de téléphone invalide'; end if;
 if coalesce(cust->>'notification_channel','whatsapp') not in ('whatsapp','email') then raise exception 'Canal de notification invalide'; end if;
 if pay->>'operator' not in ('mvola','orange_money') then raise exception 'Opérateur invalide'; end if;
 if coalesce(length(trim(pay->>'reference')),0)<3 or coalesce(length(trim(pay->>'sender_phone')),0)<8 or coalesce((pay->>'amount_ariary')::int,0)<=0 then raise exception 'Informations de transfert invalides'; end if;
 insert into customers(first_name,last_name,phone,email,notification_channel) values(trim(cust->>'first_name'),trim(cust->>'last_name'),regexp_replace(cust->>'phone','[ .-]','','g'),nullif(trim(cust->>'email'),''),coalesce(cust->>'notification_channel','whatsapp')) returning id into cid;
 for line in select value from jsonb_array_elements(payload->'lines') loop
   select * into session from sale_sessions where id=(line->>'sale_date')::date and is_open and deadline>now() for share;
   if not found then raise exception 'Cette date ne prend plus de précommandes'; end if;
   wt:=(line->>'weight_grams')::int; if wt<250 or wt>20000 then raise exception 'Quantité invalide'; end if;
   recv:=(line->>'reception')::public.reception_mode;
   if recv='delivery' and (not session.delivery_open or session.id='2026-12-25') then raise exception 'Livraison indisponible pour cette date'; end if;
   if recv='pickup' and not session.pickup_open then raise exception 'Récupération indisponible pour cette date'; end if;
   if recv='delivery' and length(trim(coalesce(line->>'address','')))<4 then raise exception 'Adresse de livraison obligatoire'; end if;
   chicken:=wt*session.chicken_price_per_gram; fee:=case when recv='delivery' then session.delivery_fee else 0 end; total:=chicken+fee; dep:=ceil(chicken*session.deposit_percent/100.0);
   insert into order_items(order_id,sale_date,weight_grams,reception,address,landmark,chicken_price_per_gram,chicken_total_ariary,delivery_fee_ariary,total_ariary,deposit_ariary,delivery_status)
   values(oid,session.id,wt,recv,nullif(trim(line->>'address'),''),nullif(trim(line->>'landmark'),''),session.chicken_price_per_gram,chicken,fee,total,dep,case when recv='delivery' then 'waiting' else 'not_applicable' end);
   item_count:=item_count+1;sum_total:=sum_total+total;sum_deposit:=sum_deposit+dep;
 end loop;
 onum:='KH-'||upper(substr(replace(oid::text,'-',''),1,8));
 insert into orders(id,order_number,tracking_token,customer_id,total_ariary,deposit_due_ariary) values(oid,onum,token,cid,sum_total,sum_deposit);
 op:=(pay->>'operator')::public.payment_operator;
 insert into payments(order_id,operator,sender_phone,reference,amount_ariary) values(oid,op,regexp_replace(pay->>'sender_phone','[ .-]','','g'),trim(pay->>'reference'),(pay->>'amount_ariary')::int);
 return jsonb_build_object('order_number',onum,'tracking_token',token,'status','pending_verification','items',item_count,'total_ariary',sum_total,'deposit_due_ariary',sum_deposit);
exception when unique_violation then raise exception 'Cette référence de transaction a déjà été utilisée';
end $$;
revoke all on function public.create_public_order(jsonb) from public;grant execute on function public.create_public_order(jsonb) to anon,authenticated;
grant select on public.sale_sessions to anon,authenticated;grant select,update on public.orders,public.order_items,public.payments to authenticated;grant select on public.customers,public.profiles,public.user_roles to authenticated;
alter publication supabase_realtime add table public.orders;alter publication supabase_realtime add table public.order_items;alter publication supabase_realtime add table public.payments;

insert into public.profiles(id, display_name)
select id, split_part(email, '@', 1) from auth.users where email = 'admin@exemple.mg';
insert into public.user_roles(user_id, role)
select id, 'super_admin' from auth.users where email = 'admin@exemple.mg';
