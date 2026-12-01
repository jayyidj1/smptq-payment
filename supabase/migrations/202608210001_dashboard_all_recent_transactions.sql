begin;

-- Preserve every existing admin resource and decorate only the dashboard
-- response with one unified, lightweight recent transaction list.
do $$
begin
  if to_regprocedure('public.admin_get_resource_base(text,jsonb)') is null then
    if to_regprocedure('public.admin_get_resource(text,jsonb)') is null then
      raise exception 'Fungsi public.admin_get_resource belum tersedia';
    end if;

    alter function public.admin_get_resource(text, jsonb)
      rename to admin_get_resource_base;
  end if;
end
$$;

create or replace function public.admin_get_resource(
  p_resource text,
  p_filters jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_result jsonb;
  v_recent jsonb;
begin
  v_result := public.admin_get_resource_base(p_resource, p_filters);

  if p_resource <> 'dashboard' then
    return v_result;
  end if;

  select coalesce(
    jsonb_agg(to_jsonb(t) order by t.payment_date desc, t.transaction_time desc, t.id desc),
    '[]'::jsonb
  )
  into v_recent
  from (
    select *
    from (
      select
        'BULAN-' || b.bulan_id as id,
        b.bulan_date_pay as payment_date,
        coalesce(b.bulan_last_update, b.bulan_input_date) as transaction_time,
        'student_payment'::text as transaction_type,
        s.student_full_name,
        po.pos_name || ' ' || m.month_name as description,
        b.bulan_bill as amount,
        b.bulan_number_pay as receipt_number
      from public.bulan b
      join public.student s on s.student_id = b.student_student_id
      join public.payment p on p.payment_id = b.payment_payment_id
      join public.pos po on po.pos_id = p.pos_pos_id
      join public.month m on m.month_id = b.month_month_id
      where b.bulan_status

      union all

      select
        'BEBAS-' || bp.bebas_pay_id,
        bp.bebas_pay_input_date,
        bp.bebas_pay_last_update,
        'student_payment'::text,
        s.student_full_name,
        po.pos_name || coalesce(' - ' || nullif(bp.bebas_pay_desc, ''), ''),
        bp.bebas_pay_bill,
        bp.bebas_pay_number
      from public.bebas_pay bp
      join public.bebas bf on bf.bebas_id = bp.bebas_bebas_id
      join public.student s on s.student_id = bf.student_student_id
      join public.payment p on p.payment_id = bf.payment_payment_id
      join public.pos po on po.pos_id = p.pos_pos_id

      union all

      select
        'DEBIT-' || d.debit_id,
        d.debit_date,
        coalesce(d.debit_last_update, d.debit_input_date),
        'income'::text,
        coalesce(u.user_full_name, 'Admin'),
        coalesce(nullif(d.debit_desc, ''), 'Pemasukan'),
        d.debit_value,
        null::text
      from public.debit d
      left join public.users u on u.user_id = d.user_user_id

      union all

      select
        'KREDIT-' || k.kredit_id,
        k.kredit_date,
        coalesce(k.kredit_last_update, k.kredit_input_date),
        'expense'::text,
        coalesce(u.user_full_name, 'Admin'),
        coalesce(nullif(k.kredit_desc, ''), 'Pengeluaran'),
        k.kredit_value,
        null::text
      from public.kredit k
      left join public.users u on u.user_id = k.user_user_id
    ) all_transactions
    where payment_date is not null
    order by payment_date desc, transaction_time desc, id desc
    limit 5
  ) t;

  return jsonb_set(v_result, '{recent_transactions}', v_recent, true);
end
$$;

revoke all on function public.admin_get_resource(text, jsonb) from public;
grant execute on function public.admin_get_resource(text, jsonb) to authenticated;

commit;
