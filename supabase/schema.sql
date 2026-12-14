-- تَذكار: قاعدة بيانات لوحة الفريق (Supabase)
-- شغّل هذا الملف مرة واحدة في SQL Editor

-- جداول عامة: كل صف = معرّف + بيانات JSON
create table if not exists public.products (id text primary key default gen_random_uuid()::text, data jsonb not null default '{}', updated_at timestamptz default now());
create table if not exists public.orders   (id text primary key default gen_random_uuid()::text, data jsonb not null default '{}', updated_at timestamptz default now());
create table if not exists public.corp     (id text primary key default gen_random_uuid()::text, data jsonb not null default '{}', updated_at timestamptz default now());
create table if not exists public.settings (id text primary key, data jsonb not null default '{}', updated_at timestamptz default now());

-- الفريق: admin = مدير، staff = فريق الطلبات
create table if not exists public.staff (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text,
  name text default '',
  role text not null default 'staff' check (role in ('admin','staff'))
);

create or replace function public.is_staff() returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.staff where user_id = auth.uid()) $$;
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.staff where user_id = auth.uid() and role = 'admin') $$;

-- كل مستخدم جديد يضيفه المدير من لوحة Supabase يصبح «فريق الطلبات» تلقائياً
create or replace function public.on_new_user() returns trigger language plpgsql security definer set search_path = public as
$$ begin insert into public.staff (user_id, email) values (new.id, new.email) on conflict do nothing; return new; end $$;
drop trigger if exists tazkar_new_user on auth.users;
create trigger tazkar_new_user after insert on auth.users for each row execute function public.on_new_user();

-- رقم الطلب التلقائي T-1001 ...
create sequence if not exists public.order_no start 1001;
create or replace function public.stamp() returns trigger language plpgsql as
$$ begin
  new.updated_at = now();
  if tg_table_name = 'orders' and tg_op = 'INSERT' and coalesce(new.data->>'no','') = '' then
    new.data = new.data || jsonb_build_object('no', 'T-' || nextval('public.order_no'));
  end if;
  return new;
end $$;
drop trigger if exists stamp_orders on public.orders;   create trigger stamp_orders before insert or update on public.orders for each row execute function public.stamp();
drop trigger if exists stamp_corp on public.corp;       create trigger stamp_corp before insert or update on public.corp for each row execute function public.stamp();
drop trigger if exists stamp_products on public.products; create trigger stamp_products before insert or update on public.products for each row execute function public.stamp();

-- الصلاحيات
alter table public.products enable row level security;
alter table public.orders   enable row level security;
alter table public.corp     enable row level security;
alter table public.settings enable row level security;
alter table public.staff    enable row level security;

drop policy if exists p_read on public.products;  create policy p_read on public.products for select using (coalesce((data->>'active')::boolean, true) or public.is_staff());
drop policy if exists p_write on public.products; create policy p_write on public.products for all using (public.is_admin()) with check (public.is_admin());

drop policy if exists s_read on public.settings;  create policy s_read on public.settings for select using (true);
drop policy if exists s_write on public.settings; create policy s_write on public.settings for all using (public.is_admin()) with check (public.is_admin());

drop policy if exists o_team on public.orders;    create policy o_team on public.orders for all using (public.is_staff()) with check (public.is_staff());
drop policy if exists o_new on public.orders;     create policy o_new on public.orders for insert to anon with check (data->>'status' = 'new' and data->>'channel' = 'الموقع');
drop policy if exists c_team on public.corp;      create policy c_team on public.corp for all using (public.is_staff()) with check (public.is_staff());
drop policy if exists c_new on public.corp;       create policy c_new on public.corp for insert to anon with check (data->>'stage' = 'quote' and data->>'channel' = 'الموقع');

drop policy if exists st_read on public.staff;    create policy st_read on public.staff for select using (public.is_staff());
drop policy if exists st_write on public.staff;   create policy st_write on public.staff for update using (public.is_admin()) with check (public.is_admin());

-- التحديث الحي في اللوحة
do $$ begin
  begin alter publication supabase_realtime add table public.products; exception when others then null; end;
  begin alter publication supabase_realtime add table public.orders;   exception when others then null; end;
  begin alter publication supabase_realtime add table public.corp;     exception when others then null; end;
  begin alter publication supabase_realtime add table public.settings; exception when others then null; end;
end $$;

-- صور المنتجات
insert into storage.buckets (id, name, public) values ('products', 'products', true) on conflict (id) do nothing;
drop policy if exists img_read on storage.objects;  create policy img_read on storage.objects for select using (bucket_id = 'products');
drop policy if exists img_write on storage.objects; create policy img_write on storage.objects for insert with check (bucket_id = 'products' and public.is_admin());
drop policy if exists img_del on storage.objects;   create policy img_del on storage.objects for delete using (bucket_id = 'products' and public.is_admin());
