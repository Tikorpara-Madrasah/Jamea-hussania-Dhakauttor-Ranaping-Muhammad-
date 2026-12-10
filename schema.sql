-- Supabase PostgreSQL starter schema for Jamea Hussainia
-- Run only after creating a Supabase project and reviewing roles/policies.
create extension if not exists pgcrypto;
create type public.app_role as enum ('super_admin','academic_admin','teacher','office_staff','student','guardian');
create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 full_name text not null,
 phone text,
 role public.app_role not null default 'student',
 preferred_language text not null default 'bn' check (preferred_language in ('bn','ar','en')),
 created_at timestamptz not null default now()
);
create table public.departments (
 id uuid primary key default gen_random_uuid(),
 name_bn text not null,
 name_ar text,
 name_en text,
 is_active boolean not null default true
);
insert into public.departments(name_bn,name_ar,name_en) values
('নূরানী বিভাগ','قسم النوراني','Nurani'),
('নাজেরা বিভাগ','قسم الناظرة','Nazera'),
('হিফজ বিভাগ','قسم الحفظ','Hifz'),
('কিতাব বিভাগ','قسم الكتب','Kitab');
create table public.classes (
 id uuid primary key default gen_random_uuid(), department_id uuid not null references public.departments(id),
 name_bn text not null, name_ar text, name_en text, academic_year integer not null
);
create table public.students (
 id uuid primary key default gen_random_uuid(), student_code text unique not null,
 profile_id uuid unique references public.profiles(id), full_name_bn text not null,
 full_name_ar text, full_name_en text, photo_path text, date_of_birth date,
 guardian_name text, guardian_phone text, address text, department_id uuid references public.departments(id),
 class_id uuid references public.classes(id), admission_date date not null default current_date,
 status text not null default 'pending' check(status in ('pending','active','graduated','transferred','inactive')),
 created_at timestamptz not null default now()
);
create table public.notices (
 id uuid primary key default gen_random_uuid(), title_bn text not null, title_ar text, title_en text,
 body_bn text, body_ar text, body_en text, audience text not null default 'all',
 published boolean not null default false, publish_at timestamptz, created_by uuid references public.profiles(id),
 created_at timestamptz not null default now()
);
create table public.attendance (
 id uuid primary key default gen_random_uuid(), student_id uuid not null references public.students(id),
 attendance_date date not null, status text not null check(status in ('present','absent','late','leave')),
 recorded_by uuid references public.profiles(id), unique(student_id,attendance_date)
);
create table public.exams (
 id uuid primary key default gen_random_uuid(), title_bn text not null, title_ar text, title_en text,
 academic_year integer not null, department_id uuid references public.departments(id), class_id uuid references public.classes(id),
 start_date date, end_date date
);
create table public.exam_marks (
 id uuid primary key default gen_random_uuid(), exam_id uuid not null references public.exams(id) on delete cascade,
 student_id uuid not null references public.students(id) on delete cascade, subject text not null,
 full_marks numeric(7,2) not null check(full_marks>0), obtained_marks numeric(7,2) not null check(obtained_marks>=0 and obtained_marks<=full_marks),
 entered_by uuid references public.profiles(id), unique(exam_id,student_id,subject)
);
create table public.fee_transactions (
 id uuid primary key default gen_random_uuid(), student_id uuid not null references public.students(id),
 amount numeric(10,2) not null check(amount>=0), transaction_type text not null check(transaction_type in ('fee','payment','refund')),
 description text, paid_at timestamptz not null default now(), recorded_by uuid references public.profiles(id)
);
-- IMPORTANT: Enable RLS on every table and add tested role-based policies before importing real student data.
-- Never expose the Supabase service-role key in browser code.
