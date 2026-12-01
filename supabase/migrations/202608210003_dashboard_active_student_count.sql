begin;

create or replace function public.admin_active_student_count()
returns bigint
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_count bigint;
begin
  perform private.require_staff();

  select count(*)
  into v_count
  from public.student
  where student_status is true;

  return coalesce(v_count, 0);
end
$$;

revoke all on function public.admin_active_student_count() from public;
grant execute on function public.admin_active_student_count() to authenticated;

commit;
