-- Schema exclusivo do TR. Execute em um projeto Supabase dedicado ao trabalho.
-- Adicione usuários autorizados via Authentication e tr_members; não permita acesso anônimo.
begin;
create table public.tr_members (
 user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.tr_members enable row level security;
revoke all on public.tr_members from anon, authenticated;
grant select on public.tr_members to authenticated;
create policy tr_member_self on public.tr_members for select to authenticated using (user_id=(select auth.uid()));
create table public.tr_tasks (
 id text primary key,
 group_no smallint not null check(group_no between 1 and 4),
 position integer not null,
 rec text not null,
 topic text not null,
 task text not null,
 priority text,
 dependency text,
 done boolean not null default false,
 assignee text not null default '',
 notes text not null default '',
 completed_at timestamptz,
 completed_by uuid references auth.users(id),
 updated_by uuid references auth.users(id),
 updated_at timestamptz not null default now(),
 revision integer not null default 0,
 unique(group_no,position)
);
alter table public.tr_tasks enable row level security;
revoke all on public.tr_tasks from anon, authenticated;
grant select on public.tr_tasks to authenticated;
grant update(done,assignee,notes,completed_at) on public.tr_tasks to authenticated;
create policy tr_tasks_read on public.tr_tasks for select to authenticated using (exists(select 1 from public.tr_members m where m.user_id=(select auth.uid())));
create policy tr_tasks_update on public.tr_tasks for update to authenticated using (exists(select 1 from public.tr_members m where m.user_id=(select auth.uid()))) with check (exists(select 1 from public.tr_members m where m.user_id=(select auth.uid())));
create function public.tr_set_updated() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 new.updated_at=now();
 new.updated_by=auth.uid();
 new.revision=old.revision+1;
 if new.done and not old.done then new.completed_at=now(); new.completed_by=auth.uid();
 elsif not new.done then new.completed_at=null; new.completed_by=null;
 else new.completed_at=old.completed_at; new.completed_by=old.completed_by;
 end if;
 return new;
end $$;
revoke execute on function public.tr_set_updated() from public, anon, authenticated;
create trigger tr_tasks_updated before update on public.tr_tasks for each row execute function public.tr_set_updated();
commit;
