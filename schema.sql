-- Run in the Supabase SQL Editor. "if not exists" will not change tables you already made.
create table if not exists public.inbox_items (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  dedupe_key text not null unique,
  name text not null check (char_length(name) between 1 and 120),
  email text not null check (char_length(email) <= 254),
  message text not null check (char_length(message) between 1 and 2000),
  item_type text not null check (item_type in ('Lead','Ticket','Unclear')),
  priority text not null check (priority in ('Low','Medium','High')),
  classification_source text not null default 'rules'
    check (classification_source in ('rules','ai','fallback')),
  ai_summary text,
  ai_confidence numeric(3,2) check (ai_confidence between 0 and 1),
  risky_action text check (risky_action in ('refund','cancellation','account_deletion','legal_complaint')),
  requires_approval boolean not null default false,
  approval_status text not null default 'not_required'
    check (approval_status in ('not_required','pending','approved','rejected','timeout')),
  status text not null default 'New'
    check (status in ('New','Processed','Pending approval','Approved','Rejected','Timed out','Needs review')),
  action_simulated boolean not null default false,
  check (not action_simulated or approval_status = 'approved')
);

create table if not exists public.audit_logs (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  item_id uuid references public.inbox_items (id) on delete set null,
  event_type text not null,
  actor text not null,
  old_status text,
  new_status text,
  details jsonb
);

alter table public.inbox_items enable row level security;
alter table public.audit_logs enable row level security;

revoke all on public.inbox_items, public.audit_logs from anon, authenticated;
grant select, insert, update, delete on public.inbox_items, public.audit_logs to service_role;
