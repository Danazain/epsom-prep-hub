-- EPSOM Prep Hub: initial backend foundation. Run in a NEW test project only.
begin;
create schema if not exists private;
revoke all on schema private from public;
create table public.staff (
 user_id uuid primary key references auth.users(id),
 display_name text not null, role text not null check(role in ('admin','teacher')),
 active boolean not null default true
);
create table public.academic_years (
 id uuid primary key default gen_random_uuid(), label text unique not null,
 active boolean not null default false, archived boolean not null default false,
 check(not (active and archived))
);
create unique index one_active_academic_year on public.academic_years(active) where active;
create table public.classes (
 id uuid primary key default gen_random_uuid(), year_id uuid not null references public.academic_years(id),
 year_group integer not null check(year_group between 1 and 6), label text not null,
 unique(year_id,label)
);
create table public.assignments (
 staff_id uuid references public.staff(user_id), class_id uuid references public.classes(id),
 primary key(staff_id,class_id)
);
create table public.terms (
 id uuid primary key default gen_random_uuid(), year_id uuid not null references public.academic_years(id),
 label text not null, position integer not null, locked boolean not null default false,
 unique(year_id,position), unique(id,year_id)
);
create table public.curriculum (
 year_id uuid references public.academic_years(id), year_group integer check(year_group between 1 and 6),
 content jsonb not null, primary key(year_id,year_group)
);
create table public.settings (key text primary key, value jsonb not null);
create table public.progress (
 class_id uuid references public.classes(id), term_id uuid references public.terms(id),
 item_type text not null check(item_type in ('unit','skill','standard')), item_id text not null,
 status text not null, updated_by uuid not null default auth.uid() references public.staff(user_id),
 updated_at timestamptz not null default now(), primary key(class_id,term_id,item_type,item_id)
);
create table public.evidence (
 id uuid primary key default gen_random_uuid(), class_id uuid not null references public.classes(id), term_id uuid not null references public.terms(id),
 unit_id text, category text not null, title text not null, notes text, resource_url text,
 object_path text unique, uploaded_by uuid not null default auth.uid() references public.staff(user_id),
 created_at timestamptz not null default now(),
 check(object_path is null or split_part(object_path,'/',1)=class_id::text and split_part(object_path,'/',2)=term_id::text and split_part(object_path,'/',3)=uploaded_by::text),
 check(resource_url is null or resource_url ~ '^https://')
);
create table public.comments (
 id uuid primary key default gen_random_uuid(), class_id uuid not null references public.classes(id), term_id uuid not null references public.terms(id),
 body text not null, author_id uuid not null default auth.uid() references public.staff(user_id), created_at timestamptz not null default now()
);
create function private.is_admin() returns boolean language sql stable security definer set search_path='' as $$select exists(select 1 from public.staff where user_id=auth.uid() and active and role='admin')$$;
create function private.is_staff() returns boolean language sql stable security definer set search_path='' as $$select exists(select 1 from public.staff where user_id=auth.uid() and active)$$;
create function private.can_read_class(c uuid) returns boolean language sql stable security definer set search_path='' as $$select private.is_admin() or (private.is_staff() and exists(select 1 from public.assignments where staff_id=auth.uid() and class_id=c))$$;
create function private.valid_context(c uuid,t uuid,writing boolean) returns boolean language sql stable security definer set search_path='' as $$select private.can_read_class(c) and exists(select 1 from public.classes x join public.terms y on y.year_id=x.year_id join public.academic_years a on a.id=x.year_id where x.id=c and y.id=t and (not writing or (not y.locked and not a.archived)))$$;
revoke all on all functions in schema private from public;
grant usage on schema private to authenticated;
grant execute on all functions in schema private to authenticated;
-- Explicit grants and RLS on every application table.
do $$declare t text; begin foreach t in array array['staff','academic_years','classes','assignments','terms','curriculum','settings','progress','evidence','comments'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from anon, authenticated',t);
 execute format('grant select, insert, update, delete on public.%I to authenticated',t);
 end loop; end$$;
create policy staff_read on public.staff for select to authenticated using(private.is_admin() or (user_id=auth.uid() and active));
-- Staff identity and role provisioning intentionally remains in SQL dashboard for this first stage.
create policy staff_admin_update on public.staff for update to authenticated using(private.is_admin()) with check(private.is_admin());
create policy assignments_read on public.assignments for select to authenticated using(private.is_admin() or (staff_id=auth.uid() and private.is_staff()));
create policy assignments_admin on public.assignments for all to authenticated using(private.is_admin()) with check(private.is_admin());
create policy year_read on public.academic_years for select to authenticated using(private.is_staff());
create policy year_admin on public.academic_years for all to authenticated using(private.is_admin()) with check(private.is_admin());
create policy class_read on public.classes for select to authenticated using(private.can_read_class(id));
create policy class_admin on public.classes for all to authenticated using(private.is_admin()) with check(private.is_admin());
create policy term_read on public.terms for select to authenticated using(private.is_staff());
create policy term_admin on public.terms for all to authenticated using(private.is_admin()) with check(private.is_admin());
create policy curriculum_read on public.curriculum for select to authenticated using(private.is_admin() or exists(select 1 from public.classes c where c.year_id=curriculum.year_id and c.year_group=curriculum.year_group and private.can_read_class(c.id)));
create policy curriculum_admin on public.curriculum for all to authenticated using(private.is_admin()) with check(private.is_admin());
create policy settings_read on public.settings for select to authenticated using(private.is_staff());
create policy settings_admin on public.settings for all to authenticated using(private.is_admin()) with check(private.is_admin());
create policy progress_read on public.progress for select to authenticated using(private.valid_context(class_id,term_id,false));
create policy progress_add on public.progress for insert to authenticated with check(private.valid_context(class_id,term_id,true) and updated_by=auth.uid());
create policy progress_edit on public.progress for update to authenticated using(private.valid_context(class_id,term_id,true)) with check(private.valid_context(class_id,term_id,true) and updated_by=auth.uid());
create policy evidence_read on public.evidence for select to authenticated using(private.valid_context(class_id,term_id,false));
create policy evidence_add on public.evidence for insert to authenticated with check(private.valid_context(class_id,term_id,true) and uploaded_by=auth.uid());
-- No updates or deletes of evidence or comments in this initial migration.
create policy comments_read on public.comments for select to authenticated using(private.valid_context(class_id,term_id,false));
create policy comments_add on public.comments for insert to authenticated with check(private.valid_context(class_id,term_id,true) and author_id=auth.uid());
insert into storage.buckets(id,name,public,file_size_limit) values('prep-evidence','prep-evidence',false,10485760);
-- File paths: class UUID / term UUID / uploader UUID / random filename.
-- Compare strings instead of casting arbitrary path segments to UUID.
create policy prep_file_read on storage.objects for select to authenticated using(bucket_id='prep-evidence' and exists(select 1 from public.evidence e where e.object_path=name and private.valid_context(e.class_id,e.term_id,false)));
create policy prep_file_add on storage.objects for insert to authenticated with check(bucket_id='prep-evidence' and exists(select 1 from public.evidence e where e.object_path=name and e.uploaded_by=auth.uid() and private.valid_context(e.class_id,e.term_id,true)));
insert into public.academic_years(label,active) values('2026–2027',true);
insert into public.terms(year_id,label,position) select id,'Term '||n,n from public.academic_years cross join generate_series(1,3) n;
insert into public.settings values ('year_colors','["#B45309","#15803D","#0369A1","#7E22CE","#BE185D","#0F766E"]'),('statuses','["Not started","Planned","In progress","Taught","Reinforced","Assessed","Completed","Requires reinforcement","Deferred","Needs support"]');
commit;
