-- السماح لترقيم الطلبات بالعمل حين يرسل الزبون طلباً من الموقع
alter function public.stamp() security definer set search_path = public;
