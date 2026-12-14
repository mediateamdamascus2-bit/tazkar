-- أي حساب جديد يبدأ «بانتظار الموافقة» ولا يرى شيئاً حتى يعتمده المدير
alter table public.staff drop constraint if exists staff_role_check;
alter table public.staff add constraint staff_role_check check (role in ('admin','staff','pending'));
alter table public.staff alter column role set default 'pending';
update public.staff set role = 'pending' where role = 'staff' and not exists (select 1 from public.staff s2 where s2.role = 'admin');
create or replace function public.is_staff() returns boolean language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.staff where user_id = auth.uid() and role in ('admin','staff')) $$;
drop policy if exists st_read on public.staff;
create policy st_read on public.staff for select using (public.is_staff() or user_id = auth.uid());
