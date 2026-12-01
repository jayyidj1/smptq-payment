begin;

create or replace function public.admin_student_counts()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_result jsonb;
begin
  perform private.require_staff();

  select jsonb_build_object(
    'total_students', count(*),
    'active_students', count(*) filter (where student_status is true),
    'inactive_students', count(*) filter (where student_status is false)
  )
  into v_result
  from public.student;

  return coalesce(
    v_result,
    jsonb_build_object(
      'total_students', 0,
      'active_students', 0,
      'inactive_students', 0
    )
  );
end
$$;

revoke all on function public.admin_student_counts() from public;
grant execute on function public.admin_student_counts() to authenticated;

commit;
