-- حماية إضافية

-- 1) طلبات الزبائن من الموقع: حجم محدود وحقول متوقعة فقط
drop policy if exists o_new on public.orders;
create policy o_new on public.orders for insert to anon with check (
  data->>'status' = 'new' and data->>'channel' = 'الموقع'
  and pg_column_size(data) < 6000
  and jsonb_typeof(coalesce(data->'items','[]'::jsonb)) = 'array'
  and jsonb_array_length(coalesce(data->'items','[]'::jsonb)) <= 40
  and length(coalesce(data->>'name','')) <= 120
  and length(coalesce(data->>'gift','')) <= 1000
  and not (data ? 'no') and not (data ? 'by') and not (data ? 'paid'));
drop policy if exists c_new on public.corp;
create policy c_new on public.corp for insert to anon with check (
  data->>'stage' = 'quote' and data->>'channel' = 'الموقع'
  and pg_column_size(data) < 4000
  and length(coalesce(data->>'org','')) <= 150
  and length(coalesce(data->>'notes','')) <= 1500
  and not (data ? 'price') and not (data ? 'by'));

-- 2) منع إغراق اللوحة: حد أقصى للطلبات القادمة من الموقع
create or replace function public.site_rate_limit() returns trigger language plpgsql security definer set search_path = public as
$$ declare n int; begin
  if coalesce(auth.role(), 'anon') = 'anon' then
    execute format('select count(*) from public.%I where updated_at > now() - interval ''10 minutes'' and data->>''channel'' = ''الموقع''', tg_table_name) into n;
    if n >= 30 then raise exception 'rate limit' using errcode = 'P0001'; end if;
  end if;
  return new;
end $$;
drop trigger if exists rl_orders on public.orders; create trigger rl_orders before insert on public.orders for each row execute function public.site_rate_limit();
drop trigger if exists rl_corp on public.corp;     create trigger rl_corp before insert on public.corp for each row execute function public.site_rate_limit();

-- 3) صور المنتجات: صور فقط وبحجم أقصى 5 ميغا
update storage.buckets set file_size_limit = 5242880, allowed_mime_types = array['image/jpeg','image/png','image/webp','image/avif'] where id = 'products';
drop policy if exists img_upd on storage.objects; create policy img_upd on storage.objects for update using (bucket_id = 'products' and public.is_admin());

-- 4) الدوال الداخلية لا تُستدعى من الخارج
revoke execute on function public.on_new_user() from public, anon, authenticated;
revoke execute on function public.stamp() from public, anon, authenticated;
revoke execute on function public.site_rate_limit() from public, anon, authenticated;

-- 5) الإعدادات: المفاتيح المعروفة فقط
alter table public.settings drop constraint if exists settings_size;
alter table public.settings add constraint settings_size check (pg_column_size(data) < 4000);
