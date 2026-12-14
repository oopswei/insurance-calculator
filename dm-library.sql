-- DM 專區：公開瀏覽 PDF；僅 admin_users 管理員可上傳、修改、排序、上架／下架及刪除。
-- 在 Supabase Dashboard > SQL Editor 執行一次。

create table if not exists public.dm_library (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  category text not null default '其他',
  storage_path text not null unique,
  file_name text not null,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.dm_library enable row level security;
grant select on public.dm_library to anon, authenticated;
grant insert, update, delete on public.dm_library to authenticated;

drop policy if exists "Public can view active DM library" on public.dm_library;
create policy "Public can view active DM library"
on public.dm_library for select to anon, authenticated
using (
  is_active = true
  or exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  )
);

drop policy if exists "Admins manage DM library" on public.dm_library;
create policy "Admins manage DM library"
on public.dm_library for all to authenticated
using (
  exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  )
)
with check (
  exists (
    select 1 from public.admin_users a
    where a.user_id = (select auth.uid())
  )
);

-- 公開 bucket：訪客可讀取 PDF；寫入及刪除僅限 admin_users 管理員。
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('dm-library', 'dm-library', true, 52428800, array['application/pdf'])
on conflict (id) do update set
  public = true,
  file_size_limit = 52428800,
  allowed_mime_types = array['application/pdf'];

grant select on storage.objects to anon, authenticated;
grant insert, update, delete on storage.objects to authenticated;

drop policy if exists "Public can view DM PDFs" on storage.objects;
create policy "Public can view DM PDFs"
on storage.objects for select to anon, authenticated
using (bucket_id = 'dm-library');

drop policy if exists "Admins upload DM PDFs" on storage.objects;
create policy "Admins upload DM PDFs"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'dm-library'
  and exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
);

drop policy if exists "Admins update DM PDFs" on storage.objects;
create policy "Admins update DM PDFs"
on storage.objects for update to authenticated
using (
  bucket_id = 'dm-library'
  and exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
)
with check (
  bucket_id = 'dm-library'
  and exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
);

drop policy if exists "Admins delete DM PDFs" on storage.objects;
create policy "Admins delete DM PDFs" on storage.objects for delete to authenticated
using (
  bucket_id = 'dm-library'
  and exists (select 1 from public.admin_users a where a.user_id = (select auth.uid()))
);
