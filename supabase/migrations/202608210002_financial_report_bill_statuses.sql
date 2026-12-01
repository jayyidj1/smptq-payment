begin;

create or replace function public.admin_financial_history(
  p_start_date date default null,
  p_end_date date default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_start date := coalesce(p_start_date, date '1900-01-01');
  v_end date := coalesce(p_end_date, current_date);
  v_result jsonb;
begin
  perform private.require_staff();

  if v_start > v_end then
    raise exception 'Tanggal mulai tidak boleh melewati tanggal selesai'
      using errcode = '22007';
  end if;

  select jsonb_build_object(
    'items', coalesce(
      jsonb_agg(
        to_jsonb(report_rows)
        order by report_rows.entry_date desc,
          report_rows.transaction_time desc,
          report_rows.code desc
      ),
      '[]'::jsonb
    )
  )
  into v_result
  from (
    -- Every monthly obligation is shown, including unpaid and upcoming bills.
    select
      coalesce(nullif(b.bulan_number_pay, ''), 'TAGIHAN-BULAN-' || b.bulan_id) as code,
      s.student_full_name as student_name,
      c.class_name,
      coalesce(b.bulan_date_pay, due.due_month, b.bulan_input_date::date) as entry_date,
      coalesce(b.bulan_last_update, b.bulan_input_date) as transaction_time,
      b.bulan_bill as bill_amount,
      case when b.bulan_status then b.bulan_bill else 0::numeric end as income,
      case when b.bulan_status then 0::numeric else b.bulan_bill end as outstanding,
      0::numeric as expense,
      po.pos_name || ' ' || m.month_name as description,
      'Bulanan'::text as entry_type,
      case
        when b.bulan_status then 'Lunas'
        when due.due_month > date_trunc('month', current_date)::date then 'Akan datang'
        else 'Belum Lunas'
      end as payment_status
    from public.bulan b
    join public.student s on s.student_id = b.student_student_id
    left join public.class c on c.class_id = s.class_class_id
    join public.payment p on p.payment_id = b.payment_payment_id
    join public.period pe on pe.period_id = p.period_period_id
    join public.pos po on po.pos_id = p.pos_pos_id
    join public.month m on m.month_id = b.month_month_id
    left join lateral (
      select case
        when m.month_id between 1 and 6
          then make_date(pe.period_start, m.month_id::integer + 6, 1)
        when m.month_id between 7 and 12
          then make_date(pe.period_end, m.month_id::integer - 6, 1)
        else null
      end as due_month
    ) due on true

    union all

    -- Keep every installment/payment transaction for one-time obligations.
    select
      coalesce(nullif(bp.bebas_pay_number, ''), 'BAYAR-BEBAS-' || bp.bebas_pay_id),
      s.student_full_name,
      c.class_name,
      bp.bebas_pay_input_date,
      bp.bebas_pay_last_update,
      0::numeric,
      bp.bebas_pay_bill,
      0::numeric,
      0::numeric,
      po.pos_name || coalesce(' - ' || nullif(bp.bebas_pay_desc, ''), ''),
      'Sekali Bayar'::text,
      case
        when bf.bebas_total_pay >= bf.bebas_bill then 'Lunas'
        else 'Belum Lunas'
      end
    from public.bebas_pay bp
    join public.bebas bf on bf.bebas_id = bp.bebas_bebas_id
    join public.student s on s.student_id = bf.student_student_id
    left join public.class c on c.class_id = s.class_class_id
    join public.payment p on p.payment_id = bf.payment_payment_id
    join public.pos po on po.pos_id = p.pos_pos_id

    union all

    -- Add one outstanding row so unpaid one-time bills remain visible even
    -- when no payment transaction exists yet.
    select
      'TAGIHAN-BEBAS-' || bf.bebas_id,
      s.student_full_name,
      c.class_name,
      bf.bebas_input_date::date,
      bf.bebas_last_update,
      greatest(bf.bebas_bill - bf.bebas_total_pay, 0),
      0::numeric,
      greatest(bf.bebas_bill - bf.bebas_total_pay, 0),
      0::numeric,
      po.pos_name || ' - Sisa tagihan',
      'Sekali Bayar'::text,
      'Belum Lunas'::text
    from public.bebas bf
    join public.student s on s.student_id = bf.student_student_id
    left join public.class c on c.class_id = s.class_class_id
    join public.payment p on p.payment_id = bf.payment_payment_id
    join public.pos po on po.pos_id = p.pos_pos_id
    where greatest(bf.bebas_bill - bf.bebas_total_pay, 0) > 0

    union all

    select
      'DEBIT-' || d.debit_id,
      coalesce(u.user_full_name, 'Admin'),
      null::text,
      d.debit_date,
      coalesce(d.debit_last_update, d.debit_input_date),
      0::numeric,
      d.debit_value,
      0::numeric,
      0::numeric,
      coalesce(nullif(d.debit_desc, ''), 'Pemasukan'),
      'Pemasukan Admin'::text,
      'Tercatat'::text
    from public.debit d
    left join public.users u on u.user_id = d.user_user_id

    union all

    select
      'KREDIT-' || k.kredit_id,
      coalesce(u.user_full_name, 'Admin'),
      null::text,
      k.kredit_date,
      coalesce(k.kredit_last_update, k.kredit_input_date),
      0::numeric,
      0::numeric,
      0::numeric,
      k.kredit_value,
      coalesce(nullif(k.kredit_desc, ''), 'Pengeluaran'),
      'Pengeluaran Admin'::text,
      'Tercatat'::text
    from public.kredit k
    left join public.users u on u.user_id = k.user_user_id
  ) report_rows
  where report_rows.entry_date between v_start and v_end;

  return coalesce(v_result, jsonb_build_object('items', '[]'::jsonb));
end
$$;

revoke all on function public.admin_financial_history(date, date) from public;
grant execute on function public.admin_financial_history(date, date) to authenticated;

commit;
