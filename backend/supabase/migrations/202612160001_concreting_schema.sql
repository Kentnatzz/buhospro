-- =========================================================
 -- BuhosPro: Concreting Services Booking and Quotation System
 -- Migration: tables, roles, estimate calculation, triggers,
 --            functions (RPC), photo storage, security (RLS), grants
 -- =========================================================

 -- 1) PROFILES (one row per user, created automatically) ----
 create table if not exists public.profiles (
   id          uuid primary key references auth.users (id) on delete cascade,
   email       text,
   full_name   text not null default '',
   phone       text,
   role        text not null default 'customer'
               check (role in ('customer', 'foreman', 'admin')),



  created_at   timestamptz not null default now()
);

-- 2) SERVICES (what the company offers, with rates) ----------
-- The material factors are per cubic meter of concrete, using 40-kg
-- cement bags. Example: Class A (1:2:4) = 9 bags, 0.5 m3 sand, 1.0 m3 gravel.
create table if not exists public.services (
   id                  bigint generated always as identity primary key,
   name                text not null unique,
   description         text,
   mix_class           text not null,        -- e.g. Class A (1:2:4)
   default_thickness_cm numeric(6,2) not null default 10 check (default_thickness_cm > 0),
   rate_per_cubic_m    numeric(10,2) not null check (rate_per_cubic_m > 0),
   minimum_charge      numeric(10,2) not null default 0 check (minimum_charge >= 0),
   cement_bags_per_m3 numeric(6,2) not null check (cement_bags_per_m3 > 0),
   sand_m3_per_m3      numeric(6,3) not null default 0.5 check (sand_m3_per_m3 >= 0),
   gravel_m3_per_m3    numeric(6,3) not null default 1.0 check (gravel_m3_per_m3 >= 0),
   is_active           boolean not null default true,
   sort_order          int not null default 0,
   created_at          timestamptz not null default now()
);

-- 3) CREWS (each led by a foreman) ---------------------------
create table if not exists public.crews (
   id            bigint generated always as identity primary key,
   name          text not null unique,
   foreman_id    uuid references public.profiles (id) on delete set null,
   contact_phone text,
   members       text,      -- e.g. "Ramon, Jun, Toto"
   is_active     boolean not null default true,
   created_at    timestamptz not null default now()
);

-- 4) JOBS (a customer's request, from estimate to completion) -
create table if not exists public.jobs (
  id               bigint generated always as identity primary key,
  customer_id      uuid not null default auth.uid()
                   references public.profiles (id) on delete cascade,
  customer_name    text not null default '',
  contact_phone    text not null,
  service_id       bigint not null references public.services (id),
  site_address     text not null,
  site_city        text not null,
  length_m         numeric(8,2) not null check (length_m > 0 and length_m <= 1000),
  width_m          numeric(8,2) not null check (width_m > 0 and width_m <= 1000),
  thickness_cm     numeric(6,2) not null check (thickness_cm > 0 and thickness_cm <= 300),
  pieces           int not null default 1 check (pieces between 1 and 500),
  preferred_date   date not null,
  notes            text,
  -- Filled in by the database (see the "jobs_prepare" trigger)
  area_sqm         numeric(12,2) not null default 0,
  volume_m3        numeric(12,3) not null default 0,
  estimate_amount numeric(12,2) not null default 0,
  cement_bags      int not null default 0,
  sand_m3          numeric(10,2) not null default 0,
  gravel_m3        numeric(10,2) not null default 0,
  -- Quote (set by the admin)
  quote_amount     numeric(12,2),
  downpayment      numeric(12,2),
  quote_notes      text,
  quoted_at        timestamptz,
  -- Schedule (set by the admin)
  crew_id          bigint references public.crews (id) on delete set null,
  start_date       date,





  end_date         date,
  status           text not null default 'Requested' check (status in (
                     'Requested', 'Quoted', 'Accepted', 'Scheduled', 'In progress',
                     'Completed', 'Declined', 'Cancelled')),
  cancel_reason    text,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  check (end_date is null or end_date >= start_date)
);

create index if not exists jobs_customer_idx on public.jobs (customer_id, created_at desc);
create index if not exists jobs_crew_dates_idx on public.jobs (crew_id, start_date);
create index if not exists jobs_status_idx on public.jobs (status);

-- 5) PAYMENTS (money received outside the system) ------------
create table if not exists public.payments (
   id          bigint generated always as identity primary key,
   job_id      bigint not null references public.jobs (id) on delete cascade,
   amount      numeric(12,2) not null check (amount > 0),
   method      text not null check (method in ('Cash', 'GCash', 'Bank transfer')),
   reference   text,     -- GCash or bank reference number
   paid_on     date not null,
   note        text,
   recorded_by text not null default '',
   created_at  timestamptz not null default now()
);

create index if not exists payments_job_idx on public.payments (job_id);

-- 6) JOB UPDATES (progress posts, with an optional photo) ------
create table if not exists public.job_updates (
   id           bigint generated always as identity primary key,
   job_id       bigint not null references public.jobs (id) on delete cascade,
   author_id    uuid default auth.uid() references public.profiles (id) on delete set null,
   author_name text not null default '',
   message      text not null check (length(trim(message)) > 0),
   photo_path   text,     -- a file in the private "job-photos" bucket
   created_at   timestamptz not null default now(),
   -- A photo must sit in this job's own folder
   check (photo_path is null or split_part(photo_path, '/', 1) = job_id::text)
);

create index if not exists job_updates_job_idx on public.job_updates (job_id, created_at desc);

-- 7) HELPER FUNCTIONS ---------------------------------------
-- "security definer" lets these read tables without being blocked
-- by RLS. They only return small answers (a date, a role, true/false).

-- Today's date in the Philippines (the server itself runs on UTC)
create or replace function public.ph_today()
returns date
language sql
stable
set search_path = ''
as $$
  select (now() at time zone 'Asia/Manila')::date;
$$;

create or replace function public.my_role()
returns text
language sql
stable
security definer
set search_path = ''





as $$
  select role from public.profiles where id = (select auth.uid());
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select role = 'admin' from public.profiles where id = (select auth.uid())), false);
$$;

-- Is the logged-in user the foreman of this crew?
create or replace function public.leads_crew(p_crew_id bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
     select 1 from public.crews where id = p_crew_id and foreman_id = (select auth.uid())
  );
$$;

-- May the logged-in user see this job? (its customer, its crew's foreman, or an admin)
create or replace function public.can_view_job(p_job_id bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
     select 1 from public.jobs j
     where j.id = p_job_id
       and (j.customer_id = (select auth.uid()) or public.leads_crew(j.crew_id)
            or public.is_admin())
  );
$$;

-- May the logged-in user post progress on this job? (its foreman or an admin,
-- once the job is scheduled)
create or replace function public.can_post_update(p_job_id bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
     select 1 from public.jobs j
     where j.id = p_job_id
       and j.status in ('Scheduled', 'In progress', 'Completed')
       and (public.leads_crew(j.crew_id) or public.is_admin())
  );
$$;

-- Photo files are saved as "<job id>/<file name>". This reads the job id
-- safely (it returns null instead of failing when the folder is not a number).
create or replace function public.job_id_from_path(p_name text)
returns bigint





language sql
immutable
set search_path = ''
as $$
  select case when split_part(p_name, '/', 1) ~ '^[0-9]{1,15}$'
              then split_part(p_name, '/', 1)::bigint end;
$$;

-- 8) THE ESTIMATE ------------------------------------------
-- The website shows the same numbers instantly (app/utils/estimate.ts).
-- The database calculates them again when a request is saved, so the
-- saved estimate can never be changed by the browser.
--    area   = length x width x pieces                 (square meters)
--    volume = area x thickness / 100                  (cubic meters)
--    price = volume x rate, but at least the minimum charge
--    materials = volume x factor x 1.05 (5% allowance for waste)
create or replace function public.calc_estimate(
   p_service public.services,
   p_length numeric,
   p_width numeric,
   p_thickness_cm numeric,
   p_pieces int,
   out area_sqm numeric,
   out volume_m3 numeric,
   out amount numeric,
   out cement_bags int,
   out sand_m3 numeric,
   out gravel_m3 numeric
)
language plpgsql
immutable
set search_path = ''
as $$
begin
   area_sqm    := round(p_length * p_width * p_pieces, 2);
   volume_m3   := round(p_length * p_width * p_pieces * p_thickness_cm / 100, 3);
   amount      := greatest(round(volume_m3 * p_service.rate_per_cubic_m, 2),
                           p_service.minimum_charge);
   cement_bags := ceil(volume_m3 * p_service.cement_bags_per_m3 * 1.05);
   sand_m3     := round(volume_m3 * p_service.sand_m3_per_m3 * 1.05, 2);
   gravel_m3   := round(volume_m3 * p_service.gravel_m3_per_m3 * 1.05, 2);
end;
$$;

-- 9) TRIGGERS -----------------------------------------------

-- Create a profile when someone signs up. Everyone starts as a customer.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, full_name, phone)
  values (
     new.id,
     new.email,
     coalesce(new.raw_user_meta_data ->> 'full_name', ''),
     new.raw_user_meta_data ->> 'phone'
  );
  return new;
end;
$$;





create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Before a job is saved: check it and fill in the estimate and materials
create or replace function public.jobs_prepare()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_service public.services;
  v_calc    record;
begin
  select * into v_service from public.services where id = new.service_id;
  if v_service.id is null then
    raise exception 'Please choose a service.';
  end if;

 -- Checks for people using the website (backend scripts have no auth.uid())
 if (select auth.uid()) is not null then
   if not v_service.is_active then
     raise exception 'This service is not available right now.';
   end if;
   if new.preferred_date < public.ph_today() then
     raise exception 'The preferred date has already passed.';
   end if;
 end if;

 if coalesce(new.customer_name, '') = '' then
   select coalesce(nullif(full_name, ''), email, 'Customer') into new.customer_name
   from public.profiles where id = new.customer_id;
 end if;

  select * into v_calc
  from public.calc_estimate(v_service, new.length_m, new.width_m, new.thickness_cm, new.pieces);
  new.area_sqm         := v_calc.area_sqm;
  new.volume_m3        := v_calc.volume_m3;
  new.estimate_amount := v_calc.amount;
  new.cement_bags      := v_calc.cement_bags;
  new.sand_m3          := v_calc.sand_m3;
  new.gravel_m3        := v_calc.gravel_m3;
  return new;
end;
$$;

create trigger jobs_prepare
  before insert on public.jobs
  for each row execute function public.jobs_prepare();

-- Fill in who posted an update
create or replace function public.job_updates_prepare()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.author_id is not null and coalesce(new.author_name, '') = '' then
    select coalesce(nullif(full_name, ''), email) into new.author_name
    from public.profiles where id = new.author_id;
  end if;
  new.message := trim(new.message);





  return new;
end;
$$;

create trigger job_updates_prepare
  before insert on public.job_updates
  for each row execute function public.job_updates_prepare();

-- 10) FUNCTIONS THE APP CALLS (RPC) --------------------------

-- How much has been paid for a job
create or replace function public.paid_total(p_job_id bigint)
returns numeric
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(sum(amount), 0) from public.payments where job_id = p_job_id;
$$;

-- Admin: send (or change) the final quote
create or replace function public.send_quote(
  p_job_id bigint,
  p_amount numeric,
  p_downpayment numeric,
  p_notes text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Only admins can send quotes.';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'Enter the quote amount.';
  end if;
  if p_downpayment is null or p_downpayment < 0 or p_downpayment > p_amount then
    raise exception 'The downpayment must be between 0 and the quote amount.';
  end if;

  update public.jobs
  set quote_amount = p_amount,
      downpayment = p_downpayment,
      quote_notes = nullif(trim(coalesce(p_notes, '')), ''),
      quoted_at = now(),
      status = 'Quoted',
      updated_at = now()
  where id = p_job_id and status in ('Requested', 'Quoted');

  if not found then
     raise exception 'Only new or already-quoted jobs can get a quote.';
  end if;
end;
$$;

-- Customer: accept or decline the quote
create or replace function public.respond_to_quote(p_job_id bigint, p_accept boolean)
returns void
language plpgsql
security definer





set search_path = ''
as $$
begin
  update public.jobs
  set status = case when p_accept then 'Accepted' else 'Declined' end,
      updated_at = now()
  where id = p_job_id and customer_id = (select auth.uid()) and status = 'Quoted';

  if not found then
     raise exception 'This quote cannot be answered anymore.';
  end if;
end;
$$;

-- Customer (before scheduling) or admin (any time before completion): cancel
create or replace function public.cancel_job(p_job_id bigint, p_reason text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.jobs
  set status = 'Cancelled',
      cancel_reason = nullif(trim(coalesce(p_reason, '')), ''),
      updated_at = now()
  where id = p_job_id
    and (
      (customer_id = (select auth.uid()) and status in ('Requested', 'Quoted', 'Accepted'))
      or (public.is_admin() and status not in ('Completed', 'Cancelled', 'Declined'))
    );

  if not found then
     raise exception 'This job cannot be cancelled here. Please contact us.';
  end if;
end;
$$;

-- Admin: record money received
create or replace function public.record_payment(
  p_job_id bigint,
  p_amount numeric,
  p_method text,
  p_paid_on date,
  p_reference text default null,
  p_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_job public.jobs;
begin
  if not public.is_admin() then
    raise exception 'Only admins can record payments.';
  end if;

  -- Lock the job so two payments saved at once cannot both pass the check
  select * into v_job from public.jobs where id = p_job_id for update;
  -- "v_job.id is null" first: if the job does not exist, v_job.status is NULL,
  -- and "NULL not in (...)" is NULL, not true, so the check alone would pass
  if v_job.id is null





    or v_job.status not in ('Accepted', 'Scheduled', 'In progress', 'Completed') then
   raise exception 'Payments can be recorded only after the customer accepts the quote.';
 end if;
 if p_amount is null or p_amount <= 0 then
   raise exception 'Enter the amount received.';
 end if;
 if public.paid_total(p_job_id) + p_amount > v_job.quote_amount then
   raise exception 'That is more than the remaining balance of %.',
     v_job.quote_amount - public.paid_total(p_job_id);
 end if;
 if p_paid_on is null or p_paid_on > public.ph_today() then
   raise exception 'The payment date cannot be in the future.';
 end if;

  insert into public.payments (job_id, amount, method, reference, paid_on, note, recorded_by)
  values (
     p_job_id, p_amount, p_method,
     nullif(trim(coalesce(p_reference, '')), ''), p_paid_on,
     nullif(trim(coalesce(p_note, '')), ''),
     (select coalesce(nullif(full_name, ''), email) from public.profiles
      where id = (select auth.uid()))
  );
end;
$$;

-- Admin: assign a crew and dates. No downpayment, no schedule, and a crew
-- can never be booked on two jobs on the same day.
create or replace function public.schedule_job(
  p_job_id bigint,
  p_crew_id bigint,
  p_start date,
  p_end date
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_job      public.jobs;
  v_crew     public.crews;
  v_conflict bigint;
begin
  if not public.is_admin() then
    raise exception 'Only admins can schedule jobs.';
  end if;

 select * into v_job from public.jobs where id = p_job_id for update;
 if v_job.id is null or v_job.status not in ('Accepted', 'Scheduled') then
   raise exception 'Only accepted jobs can be scheduled.';
 end if;
 if public.paid_total(p_job_id) < v_job.downpayment then
   raise exception 'Record the downpayment of % first.', v_job.downpayment;
 end if;

 -- Lock the crew too, so two jobs cannot grab the same days at once
 select * into v_crew from public.crews where id = p_crew_id for update;
 if v_crew.id is null or not v_crew.is_active then
   raise exception 'Choose an active crew.';
 end if;
 if p_start is null or p_end is null or p_end < p_start then
   raise exception 'The end date cannot be before the start date.';
 end if;
 if p_start < public.ph_today() then





   raise exception 'The start date has already passed.';
 end if;

 -- daterange(start, end, '[]') includes both days; && means "overlaps"
 select id into v_conflict
 from public.jobs
 where crew_id = p_crew_id
   and id <> p_job_id
   and status in ('Scheduled', 'In progress')
   and daterange(start_date, end_date, '[]') && daterange(p_start, p_end, '[]')
 limit 1;
 if v_conflict is not null then
   raise exception '% already has job #% on some of these days.', v_crew.name, v_conflict;
 end if;

  update public.jobs
  set crew_id = p_crew_id, start_date = p_start, end_date = p_end,
      status = 'Scheduled', updated_at = now()
  where id = p_job_id;
end;
$$;

-- Foreman of the job's crew (or admin): Scheduled -> In progress -> Completed
create or replace function public.advance_job(p_job_id bigint)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_job public.jobs;
  v_next text;
begin
  select * into v_job from public.jobs where id = p_job_id for update;
  if v_job.id is null or not (public.leads_crew(v_job.crew_id) or public.is_admin()) then
    raise exception 'Job not found.';
  end if;

 v_next := case v_job.status
   when 'Scheduled' then 'In progress'
   when 'In progress' then 'Completed'
 end;
 if v_next is null then
   raise exception 'A job that is "%" cannot move forward.', v_job.status;
 end if;

  update public.jobs set status = v_next, updated_at = now() where id = p_job_id;
  return v_next;
end;
$$;

-- Admin: change someone's role
create or replace function public.set_user_role(p_user_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'Only admins can change roles.';
  end if;
  if p_user_id = (select auth.uid()) then
    raise exception 'You cannot change your own role.';





  end if;
  if p_role not in ('customer', 'foreman', 'admin') then
     raise exception 'Unknown role.';
  end if;
  update public.profiles set role = p_role where id = p_user_id;
end;
$$;

-- Numbers for the admin overview page
create or replace function public.admin_overview()
returns json
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_month_start date := date_trunc('month', public.ph_today())::date;
begin
  if not public.is_admin() then
     raise exception 'Only admins can see the overview.';
  end if;
  return json_build_object(
     'new_requests',   (select count(*) from public.jobs where status = 'Requested'),
     'awaiting_reply', (select count(*) from public.jobs where status = 'Quoted'),
     'to_schedule',    (select count(*) from public.jobs where status = 'Accepted'),
     'in_progress',    (select count(*) from public.jobs where status = 'In progress'),
     'next_7_days',    (select count(*) from public.jobs
                        where status = 'Scheduled'
                          and start_date between public.ph_today() and public.ph_today() + 7),
     'completed_this_month', (select count(*) from public.jobs
                              where status = 'Completed' and updated_at >= v_month_start),
     'collected_this_month', (select coalesce(sum(amount), 0) from public.payments
                              where paid_on >= v_month_start),
     'unpaid_balance', (select coalesce(sum(j.quote_amount - public.paid_total(j.id)), 0)
                        from public.jobs j
                        where j.status in ('Accepted', 'Scheduled', 'In progress', 'Completed'))
  );
end;
$$;

-- 11) ROW LEVEL SECURITY ------------------------------------
alter table public.profiles    enable row level security;
alter table public.services    enable row level security;
alter table public.crews       enable row level security;
alter table public.jobs        enable row level security;
alter table public.payments    enable row level security;
alter table public.job_updates enable row level security;

-- Profiles: your own, or all if admin
create policy "View own profile, or all if admin"
  on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select public.is_admin()));

create policy "Update own profile"
  on public.profiles for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- Services: active ones are public; admins see and manage all
create policy "Anyone can view active services"
  on public.services for select to anon, authenticated
  using (is_active);





create policy "Admins view all services"
  on public.services for select to authenticated
  using ((select public.is_admin()));

create policy "Admins add services"
  on public.services for insert to authenticated
  with check ((select public.is_admin()));

create policy "Admins edit services"
  on public.services for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- Crews: logged-in users can see crew names (customers see their crew);
-- admins manage them
create policy "Logged-in users view crews"
  on public.crews for select to authenticated
  using (true);

create policy "Admins add crews"
  on public.crews for insert to authenticated
  with check ((select public.is_admin()));

create policy "Admins edit crews"
  on public.crews for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- Jobs: customers see theirs, foremen see their crew's, admins see all.
-- Customers create requests; every change after that goes through the functions.
create policy "View own jobs, your crew's jobs, or all if admin"
  on public.jobs for select to authenticated
  using (
     customer_id = (select auth.uid())
     or public.leads_crew(crew_id)
     or (select public.is_admin())
  );

create policy "Customers send job requests"
  on public.jobs for insert to authenticated
  with check (customer_id = (select auth.uid()));

-- Payments: the job's customer and admins can see them; only the
-- record_payment function adds them; admins may delete a mistake
create policy "Customers see payments for their jobs, admins see all"
  on public.payments for select to authenticated
  using (
     (select public.is_admin())
     or exists (select 1 from public.jobs j
                where j.id = job_id and j.customer_id = (select auth.uid()))
  );

create policy "Admins delete payments"
  on public.payments for delete to authenticated
  using ((select public.is_admin()));

-- Updates: everyone who can see the job; foremen of the crew and admins post
create policy "View updates of jobs you can see"
  on public.job_updates for select to authenticated
  using (public.can_view_job(job_id));

create policy "Foremen and admins post updates"
  on public.job_updates for insert to authenticated
  with check (author_id = (select auth.uid()) and public.can_post_update(job_id));





create policy "Authors and admins delete updates"
  on public.job_updates for delete to authenticated
  using (author_id = (select auth.uid()) or (select public.is_admin()));

-- 12) GRANTS ------------------------------------------------
-- New Supabase projects do not expose tables automatically.
-- Column lists limit WHICH columns a role may write: a customer cannot
-- set their own estimate, status, quote, or schedule.
grant select on public.profiles to authenticated;
grant update (full_name, phone) on public.profiles to authenticated;

grant select on public.services to anon, authenticated;
grant insert (name, description, mix_class, default_thickness_cm, rate_per_cubic_m,
              minimum_charge, cement_bags_per_m3, sand_m3_per_m3, gravel_m3_per_m3,
              is_active, sort_order)
  on public.services to authenticated;
grant update (name, description, mix_class, default_thickness_cm, rate_per_cubic_m,
              minimum_charge, cement_bags_per_m3, sand_m3_per_m3, gravel_m3_per_m3,
              is_active, sort_order)
  on public.services to authenticated;

grant select on public.crews to authenticated;
grant insert (name, foreman_id, contact_phone, members, is_active)
  on public.crews to authenticated;
grant update (name, foreman_id, contact_phone, members, is_active)
  on public.crews to authenticated;

grant select on public.jobs to authenticated;
grant insert (service_id, contact_phone, site_address, site_city, length_m, width_m,
              thickness_cm, pieces, preferred_date, notes)
  on public.jobs to authenticated;

grant select, delete on public.payments to authenticated;

grant select, delete on public.job_updates to authenticated;
grant insert (job_id, message, photo_path) on public.job_updates to authenticated;

grant select, insert, update, delete
  on public.profiles, public.services, public.crews, public.jobs,
     public.payments, public.job_updates
  to service_role;
grant usage, select on all sequences in schema public to authenticated, service_role;

-- Functions: revoke the default "everyone may run it", then allow who needs it.
-- Each function checks the caller itself.
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated, service_role;

-- 13) PROGRESS PHOTO STORAGE (private) ----------------------
-- Files are saved as "<job id>/<random name>.jpg". The bucket is private:
-- photos open only through short-lived signed links, which these
-- policies allow only for people who can see the job.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('job-photos', 'job-photos', false, 5242880,
        array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy "Foremen and admins upload job photos"
  on storage.objects for insert to authenticated
  with check (
     bucket_id = 'job-photos'
     and public.can_post_update(public.job_id_from_path(name))
  );





 create policy "People who can see the job can open its photos"
   on storage.objects for select to authenticated
   using (
      bucket_id = 'job-photos'
      and public.can_view_job(public.job_id_from_path(name))
   );

 create policy "Uploaders and admins delete job photos"
   on storage.objects for delete to authenticated
   using (
      bucket_id = 'job-photos'
      and (owner_id = (select auth.uid())::text or (select public.is_admin()))
   );
