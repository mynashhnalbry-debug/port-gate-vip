-- PORT GATE VIP: فرق عمال الساحة وأرشيف مرفقات العامل
-- تم تطبيق هذه التغييرات على مشروع Supabase الحالي بتاريخ 2026-12-23.
-- لا يحذف هذا الملف أي سجل أو رقم ID أو قيمة card_number قديمة.

alter table public.workers
  add column if not exists team_name text;

-- ترحيل أسماء الفرق الموجودة أصلًا في work_unit إلى الحقل المنظم الجديد.
update public.workers set team_name = case
  when work_unit ilike '%الفرقة الأولى%' or work_unit ilike '%الفرقة الاولى%' then 'الفرقة الأولى'
  when work_unit ilike '%الفرقة الثانية%' then 'الفرقة الثانية'
  when work_unit ilike '%الفرقة الثالثة%' then 'الفرقة الثالثة'
  when work_unit ilike '%الفرقة الرابعة%' then 'الفرقة الرابعة'
  when work_unit ilike '%الفرقة الخامسة%' then 'الفرقة الخامسة'
  when work_unit ilike '%الفرقة السادسة%' then 'الفرقة السادسة'
  else team_name end
where worker_category='عمال الساحة' and team_name is null
  and (work_unit ilike '%الفرقة الأولى%' or work_unit ilike '%الفرقة الاولى%'
    or work_unit ilike '%الفرقة الثانية%' or work_unit ilike '%الفرقة الثالثة%'
    or work_unit ilike '%الفرقة الرابعة%' or work_unit ilike '%الفرقة الخامسة%'
    or work_unit ilike '%الفرقة السادسة%');

create table if not exists public.worker_attachments (
  id uuid primary key default gen_random_uuid(),
  worker_id uuid not null references public.workers(id) on delete cascade,
  attachment_type text not null check (attachment_type in ('card_image','personal_photo','national_id','other')),
  file_name text not null,
  storage_path text not null unique,
  mime_type text,
  file_size bigint,
  created_at timestamptz not null default now()
);

create index if not exists worker_attachments_worker_id_created_idx
  on public.worker_attachments(worker_id, created_at);

alter table public.worker_attachments enable row level security;

do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='worker_attachments' and policyname='worker_attachments_authenticated_all') then
    create policy worker_attachments_authenticated_all on public.worker_attachments
      for all to authenticated using (true) with check (true);
  end if;
end $$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('worker-archives', 'worker-archives', false, 10485760,
        array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict (id) do update set public=false,
  file_size_limit=excluded.file_size_limit,
  allowed_mime_types=excluded.allowed_mime_types;

do $$ begin
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='worker_archives_select_authenticated') then
    create policy worker_archives_select_authenticated on storage.objects for select to authenticated using (bucket_id='worker-archives');
  end if;
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='worker_archives_insert_authenticated') then
    create policy worker_archives_insert_authenticated on storage.objects for insert to authenticated with check (bucket_id='worker-archives');
  end if;
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='worker_archives_update_authenticated') then
    create policy worker_archives_update_authenticated on storage.objects for update to authenticated using (bucket_id='worker-archives') with check (bucket_id='worker-archives');
  end if;
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='worker_archives_delete_authenticated') then
    create policy worker_archives_delete_authenticated on storage.objects for delete to authenticated using (bucket_id='worker-archives');
  end if;
end $$;
