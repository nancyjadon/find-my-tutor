-- Find My Tutor: tables for teacher and student profiles.
--
-- Run this once in Supabase: SQL Editor > New query > paste > Run.
-- It is safe to run again. It never deletes profiles.
--
-- To approve a teacher: Table Editor > teachers > change "status" to approved.
-- To confirm a demo fee: Table Editor > demo_payments > change "status" to paid.
-- Only then can that student see that teacher's mobile number.

-- What students can see about a teacher, once approved.
create table if not exists public.teachers (
  id uuid primary key references auth.users (id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected')),
  name text not null check (char_length(name) between 1 and 120),
  subjects text not null check (char_length(subjects) between 1 and 2000),
  classes text not null check (char_length(classes) <= 4000),
  languages text not null check (char_length(languages) <= 2000),
  teaching_preferences text[] not null default '{}',
  monthly_fee integer not null check (monthly_fee >= 0),
  currency text not null check (currency ~ '^[A-Z]{3}$'),
  experience_years integer not null check (experience_years between 0 and 100),
  bio text not null default '' check (char_length(bio) <= 5000),
  qualification text not null default ''
    check (char_length(qualification) <= 2000),
  achievements text not null default ''
    check (char_length(achievements) <= 5000),
  -- Two decimals only: the area, to about 1 km, never the exact place.
  latitude numeric(5, 2) not null check (latitude between -90 and 90),
  longitude numeric(5, 2) not null check (longitude between -180 and 180),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Private. Kept apart so that it is never sent with a profile. Students get only
-- the phone, and only through request_demo_contact below.
-- The app's code check is still a demo, so these numbers are NOT verified.
create table if not exists public.teacher_contacts (
  id uuid primary key references public.teachers (id) on delete cascade,
  -- No longer asked. Teachers from before may still have one.
  email text check (char_length(email) between 3 and 320),
  phone text not null check (char_length(phone) between 5 and 25),
  country text not null check (country ~ '^[A-Z]{2}$')
);

-- Teachers from before these were asked keep them empty. save_teacher refuses
-- an empty one.
alter table public.teachers add column if not exists
  area text not null default '' check (char_length(area) <= 120);
alter table public.teacher_contacts add column if not exists
  address text not null default '' check (char_length(address) <= 300);

-- The app no longer asks for a home address. The column stays for old versions
-- of the app, and is emptied when a teacher saves again.

-- Teachers register with a mobile number instead of an email address.
alter table public.teacher_contacts alter column email drop not null;

-- Private. A student can see only their own row.
create table if not exists public.students (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 120),
  phone text not null check (char_length(phone) between 5 and 25),
  country text not null check (country ~ '^[A-Z]{2}$'),
  latitude numeric(5, 2) not null check (latitude between -90 and 90),
  longitude numeric(5, 2) not null check (longitude between -180 and 180),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Nobody can read or change anything unless a rule below allows it.
alter table public.teachers enable row level security;
alter table public.teacher_contacts enable row level security;
alter table public.students enable row level security;

revoke all on public.teachers, public.teacher_contacts, public.students
  from anon, authenticated;

grant select on public.teachers, public.teacher_contacts, public.students
  to authenticated;

-- "status" is left out on purpose, so teachers cannot approve themselves.
grant insert (id, name, subjects, classes, languages, teaching_preferences,
    monthly_fee, currency, experience_years, bio, qualification, achievements,
    latitude, longitude, area),
  update (id, name, subjects, classes, languages, teaching_preferences,
    monthly_fee, currency, experience_years, bio, qualification, achievements,
    latitude, longitude, area)
  on public.teachers to authenticated;
grant insert (id, email, phone, country, address),
  update (id, email, phone, country, address)
  on public.teacher_contacts to authenticated;
grant insert (id, name, phone, country, latitude, longitude),
  update (id, name, phone, country, latitude, longitude)
  on public.students to authenticated;

drop policy if exists "See approved teachers and yourself" on public.teachers;
create policy "See approved teachers and yourself" on public.teachers
  for select to authenticated
  using (status = 'approved' or id = (select auth.uid()));
drop policy if exists "Add your own profile" on public.teachers;
create policy "Add your own profile" on public.teachers
  for insert to authenticated with check (id = (select auth.uid()));
drop policy if exists "Change your own profile" on public.teachers;
create policy "Change your own profile" on public.teachers
  for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

drop policy if exists "Only your own contacts" on public.teacher_contacts;
create policy "Only your own contacts" on public.teacher_contacts
  for all to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

drop policy if exists "Only your own details" on public.students;
create policy "Only your own details" on public.students
  for all to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- Keeps the time of the last change.
create or replace function public.touch_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- A changed profile has to be approved again before students see it.
create or replace function public.review_changed_teacher()
returns trigger language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated'
    and (to_jsonb(new) - 'updated_at')
      is distinct from (to_jsonb(old) - 'updated_at') then
    new.status := 'pending';
  end if;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists teachers_review on public.teachers;
create trigger teachers_review before update on public.teachers
  for each row execute function public.review_changed_teacher();
drop trigger if exists students_touch on public.students;
create trigger students_touch before update on public.students
  for each row execute function public.touch_updated_at();

-- Saves both parts of a teacher together, or neither. It runs with the
-- teacher's own rights, so all the rules above still apply.
create or replace function public.save_teacher(profile jsonb, contact jsonb)
returns void language plpgsql security invoker set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if char_length(btrim(coalesce(profile ->> 'area', ''))) < 2 then
    raise exception 'The area is required'
      using errcode = '23514';
  end if;

  insert into public.teachers as t (
    id, name, subjects, classes, languages, teaching_preferences, monthly_fee,
    currency, experience_years, bio, qualification, achievements, latitude,
    longitude, area
  ) values (
    me,
    profile ->> 'name',
    profile ->> 'subjects',
    profile ->> 'classes',
    profile ->> 'languages',
    array(select jsonb_array_elements_text(profile -> 'teaching_preferences')),
    (profile ->> 'monthly_fee')::integer,
    profile ->> 'currency',
    (profile ->> 'experience_years')::integer,
    profile ->> 'bio',
    profile ->> 'qualification',
    profile ->> 'achievements',
    (profile ->> 'latitude')::numeric,
    (profile ->> 'longitude')::numeric,
    btrim(profile ->> 'area')
  )
  on conflict (id) do update set
    name = excluded.name,
    subjects = excluded.subjects,
    classes = excluded.classes,
    languages = excluded.languages,
    teaching_preferences = excluded.teaching_preferences,
    monthly_fee = excluded.monthly_fee,
    currency = excluded.currency,
    experience_years = excluded.experience_years,
    bio = excluded.bio,
    qualification = excluded.qualification,
    achievements = excluded.achievements,
    latitude = excluded.latitude,
    longitude = excluded.longitude,
    area = excluded.area;

  insert into public.teacher_contacts (id, phone, country)
  values (me, contact ->> 'phone', contact ->> 'country')
  on conflict (id) do update set
    phone = excluded.phone,
    country = excluded.country,
    address = '';
end;
$$;

revoke execute on function public.save_teacher(jsonb, jsonb) from public, anon;
grant execute on function public.save_teacher(jsonb, jsonb) to authenticated;

-- One row for each student and teacher. Students can read their own rows, but
-- only the owner, or later the payment provider, can mark one as paid.
create table if not exists public.demo_payments (
  student_id uuid not null references auth.users (id) on delete cascade,
  teacher_id uuid not null references public.teachers (id) on delete cascade,
  student_name text,
  teacher_name text not null,
  amount_inr integer not null default 99,
  status text not null default 'pending'
    check (status in ('pending', 'paid', 'refunded')),
  created_at timestamptz not null default now(),
  primary key (student_id, teacher_id)
);

alter table public.demo_payments enable row level security;
revoke all on public.demo_payments from anon, authenticated;
grant select on public.demo_payments to authenticated;
drop policy if exists "See your own demo payments" on public.demo_payments;
create policy "See your own demo payments" on public.demo_payments
  for select to authenticated using (student_id = (select auth.uid()));

-- What the owner needs to follow up a booking. "selected" means the student
-- chose the teacher but did not go on to pay, "pending" waits for the money.
alter table public.demo_payments
  add column if not exists student_phone text,
  add column if not exists demo_mode text,
  add column if not exists requested_at timestamptz,
  add column if not exists paid_at timestamptz;
alter table public.demo_payments
  drop constraint if exists demo_payments_status_check;
alter table public.demo_payments add constraint demo_payments_status_check
  check (status in ('selected', 'pending', 'paid', 'refunded'));

create or replace function public.note_demo_paid()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.status = 'paid' and new.paid_at is null then
    new.paid_at := now();
  end if;
  return new;
end;
$$;
drop trigger if exists demo_payments_paid on public.demo_payments;
create trigger demo_payments_paid before insert or update
  on public.demo_payments
  for each row execute function public.note_demo_paid();

-- Saves which teacher a student chose, and how they want the demo.
create or replace function public.choose_demo_teacher(
  teacher uuid, mode text default null
)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;
  insert into public.demo_payments as d (
    student_id, teacher_id, student_name, student_phone, teacher_name,
    demo_mode, status
  )
  select me, t.id, s.name, s.phone, t.name,
    case when mode in ('Online demo', 'Offline demo') then mode end, 'selected'
  from public.teachers t
  left join public.students s on s.id = me
  where t.id = teacher and t.status = 'approved'
  on conflict (student_id, teacher_id) do update set
    student_name = excluded.student_name,
    student_phone = excluded.student_phone,
    demo_mode = coalesce(excluded.demo_mode, d.demo_mode)
  where d.status = 'selected';
end;
$$;

revoke execute on function public.choose_demo_teacher(uuid, text)
  from public, anon;
grant execute on function public.choose_demo_teacher(uuid, text)
  to authenticated;

-- Notes that a student asks for a demo, and returns the teacher's mobile number
-- only when that student's payment is marked as paid. It may read private
-- details, so it checks everything itself.
drop function if exists public.request_demo(uuid);
drop function if exists public.request_demo_contact(uuid);
create or replace function public.request_demo_contact(
  teacher uuid, mode text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  perform public.choose_demo_teacher(teacher, mode);
  update public.demo_payments d
  set status = 'pending', requested_at = now()
  where d.student_id = me and d.teacher_id = teacher and d.status = 'selected';

  return (
    select jsonb_build_object('phone', c.phone, 'address', c.address)
    from public.demo_payments d
    join public.teacher_contacts c on c.id = d.teacher_id
    where d.student_id = me and d.teacher_id = teacher and d.status = 'paid'
  );
end;
$$;

revoke execute on function public.request_demo_contact(uuid, text)
  from public, anon;
grant execute on function public.request_demo_contact(uuid, text)
  to authenticated;
