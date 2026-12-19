-- 배송일지(수완·진월) 파일 보관함 준비
-- Supabase 대시보드 > SQL Editor 에 통째로 붙여넣고 Run 한 번 누르면 됩니다. (여러 번 눌러도 안전)

-- 1) 올린 파일 목록 표
create table if not exists public.delivery_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  branch text not null check (branch in ('suwan', 'jinwol')),
  log_date date not null,
  file_path text not null,
  file_name text not null,
  file_type text not null check (file_type in ('image', 'pdf')),
  file_size bigint,
  created_at timestamptz not null default now()
);
create index if not exists delivery_logs_branch_date on public.delivery_logs (user_id, branch, log_date desc);

alter table public.delivery_logs enable row level security;
drop policy if exists "own delivery logs" on public.delivery_logs;
create policy "own delivery logs" on public.delivery_logs
  for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- 2) 파일 보관 버킷 (비공개, 파일 하나 최대 50MB, 사진·PDF만)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('delivery-logs', 'delivery-logs', false, 52428800,
        array['image/jpeg','image/png','image/webp','image/heic','image/heif','image/gif','application/pdf'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- 3) 로그인한 본인 폴더(아이디로 시작하는 경로)만 올리기·보기·지우기
drop policy if exists "delivery logs read" on storage.objects;
drop policy if exists "delivery logs upload" on storage.objects;
drop policy if exists "delivery logs delete" on storage.objects;
create policy "delivery logs read" on storage.objects for select to authenticated
  using (bucket_id = 'delivery-logs' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "delivery logs upload" on storage.objects for insert to authenticated
  with check (bucket_id = 'delivery-logs' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "delivery logs delete" on storage.objects for delete to authenticated
  using (bucket_id = 'delivery-logs' and (storage.foldername(name))[1] = auth.uid()::text);
