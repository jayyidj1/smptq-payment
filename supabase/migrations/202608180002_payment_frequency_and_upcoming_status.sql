begin;

-- The frequency must be decided before a tariff is assigned. Changing BULAN
-- to BEBAS (or the reverse) afterwards would leave incompatible bill rows.
create or replace function private.guard_payment_frequency_after_assignment()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.payment_type <> old.payment_type
    and (
      exists (
        select 1 from public.bulan b
        where b.payment_payment_id = old.payment_id
      )
      or exists (
        select 1 from public.bebas b
        where b.payment_payment_id = old.payment_id
      )
    ) then
    raise exception 'Jenis pembayaran tidak dapat diubah setelah tarif di-assign. Hapus assignment terlebih dahulu.'
      using errcode = '23514';
  end if;
  return new;
end
$$;

drop trigger if exists payment_frequency_assignment_guard on public.payment;
create trigger payment_frequency_assignment_guard
before update of payment_type on public.payment
for each row
execute function private.guard_payment_frequency_after_assignment();

-- A school year runs July through June. The stored paid flag remains the
-- transaction truth, while is_upcoming distinguishes future obligations from
-- bills that are already due.
create or replace function private.billing_json(
  p_student_id bigint,
  p_mask_private boolean default false
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_student jsonb;
  v_monthly jsonb;
  v_free jsonb;
  v_information jsonb;
  v_remaining_monthly numeric(14, 2);
  v_remaining_free numeric(14, 2);
begin
  v_student := private.student_json(p_student_id, p_mask_private);
  if v_student is null then
    return null;
  end if;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'bulan_id', b.bulan_id,
        'bulan_bill', b.bulan_bill,
        'bulan_status', case when b.bulan_status then 1 else 0 end,
        'bulan_number_pay', b.bulan_number_pay,
        'bulan_date_pay', b.bulan_date_pay,
        'month_id', mo.month_id,
        'month_name', mo.month_name,
        'pos_name', po.pos_name,
        'period_start', pe.period_start,
        'period_end', pe.period_end,
        'due_month', due.due_month,
        'is_upcoming', (
          not b.bulan_status
          and due.due_month > date_trunc('month', current_date)::date
        ),
        'payment_frequency', 'RUTIN_BULANAN',
        'is_required', true
      ) order by pay.payment_id, mo.month_id
    ),
    '[]'::jsonb
  ),
  coalesce(sum(case when not b.bulan_status then b.bulan_bill else 0 end), 0)
  into v_monthly, v_remaining_monthly
  from public.bulan b
  left join public.month mo on mo.month_id = b.month_month_id
  left join public.payment pay on pay.payment_id = b.payment_payment_id
  left join public.pos po on po.pos_id = pay.pos_pos_id
  left join public.period pe on pe.period_id = pay.period_period_id
  left join lateral (
    select case
      when mo.month_id between 1 and 6
        then make_date(pe.period_start, mo.month_id::integer + 6, 1)
      when mo.month_id between 7 and 12
        then make_date(pe.period_end, mo.month_id::integer - 6, 1)
      else null
    end as due_month
  ) due on true
  where b.student_student_id = p_student_id;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'bebas_id', b.bebas_id,
        'bebas_bill', b.bebas_bill,
        'bebas_total_pay', b.bebas_total_pay,
        'pos_name', po.pos_name,
        'period_start', pe.period_start,
        'period_end', pe.period_end,
        'payment_frequency', 'SEKALI_BAYAR',
        'is_required', true
      ) order by b.bebas_id
    ),
    '[]'::jsonb
  ),
  coalesce(sum(greatest(b.bebas_bill - b.bebas_total_pay, 0)), 0)
  into v_free, v_remaining_free
  from public.bebas b
  left join public.payment pay on pay.payment_id = b.payment_payment_id
  left join public.pos po on po.pos_id = pay.pos_pos_id
  left join public.period pe on pe.period_id = pay.period_period_id
  where b.student_student_id = p_student_id;

  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'information_id', i.information_id,
        'information_title', i.information_title,
        'information_desc', i.information_desc,
        'information_img', i.information_img
      ) order by i.information_id desc
    ),
    '[]'::jsonb
  )
  into v_information
  from public.information i
  where i.information_publish;

  return jsonb_build_object(
    'student', v_student,
    'monthly', v_monthly,
    'free', v_free,
    'information', v_information,
    'summary', jsonb_build_object(
      'remaining_monthly', v_remaining_monthly,
      'remaining_free', v_remaining_free
    )
  );
end
$$;

revoke all on function private.guard_payment_frequency_after_assignment() from public;

commit;
