-- 手術及特定處置資料庫：Supabase SQL Editor 執行一次
create extension if not exists pgcrypto;
create table if not exists public.surgery_items (
 id uuid primary key default gen_random_uuid(),
 product_name text not null,
 item_type text not null default '',
 classification text not null default '',
 item_code text not null default '',
 item_name text not null,
 benefit_level text not null default '',
 benefit_multiple numeric null,
 search_text text not null default '',
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 updated_by uuid null references auth.users(id) on delete set null,
 constraint surgery_items_natural_key unique(product_name,item_type,classification,item_code,item_name)
);
create index if not exists surgery_items_search_idx on public.surgery_items using gin (to_tsvector('simple', search_text));
create index if not exists surgery_items_product_idx on public.surgery_items(product_name);
create or replace function public.set_surgery_item_updated_at() returns trigger language plpgsql as $$
begin
 new.updated_at=now();
 new.updated_by=auth.uid();
 new.search_text=lower(concat_ws(' ',new.product_name,new.item_type,new.classification,new.item_code,new.item_name,new.benefit_level,new.benefit_multiple::text));
 return new;
end; $$;
drop trigger if exists trg_surgery_items_updated_at on public.surgery_items;
create trigger trg_surgery_items_updated_at before insert or update on public.surgery_items for each row execute function public.set_surgery_item_updated_at();
update public.surgery_items set search_text=lower(concat_ws(' ',product_name,item_type,classification,item_code,item_name,benefit_level,benefit_multiple::text)) where search_text='';
create table if not exists public.surgery_import_batches (
 id uuid primary key default gen_random_uuid(), file_name text not null, total_rows integer not null default 0,
 inserted_or_updated integer not null default 0, created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(), notes text
);
alter table public.surgery_items enable row level security;
alter table public.surgery_import_batches enable row level security;
drop policy if exists "surgery public read" on public.surgery_items;
create policy "surgery public read" on public.surgery_items for select using (true);
drop policy if exists "surgery admin insert" on public.surgery_items;
create policy "surgery admin insert" on public.surgery_items for insert to authenticated with check (exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
drop policy if exists "surgery admin update" on public.surgery_items;
create policy "surgery admin update" on public.surgery_items for update to authenticated using (exists(select 1 from public.admin_users a where a.user_id=auth.uid())) with check (exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
drop policy if exists "surgery admin delete" on public.surgery_items;
create policy "surgery admin delete" on public.surgery_items for delete to authenticated using (exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
drop policy if exists "surgery batch admin read" on public.surgery_import_batches;
create policy "surgery batch admin read" on public.surgery_import_batches for select to authenticated using (exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
drop policy if exists "surgery batch admin insert" on public.surgery_import_batches;
create policy "surgery batch admin insert" on public.surgery_import_batches for insert to authenticated with check (exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
grant select on public.surgery_items to anon, authenticated;
grant insert, update, delete on public.surgery_items to authenticated;
grant select, insert on public.surgery_import_batches to authenticated;
