begin;

create or replace function private.monthly_bill_due_month(p_bulan_id bigint)
returns date
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select case
    when m.month_id between 1 and 6 then make_date(p.period_start, m.month_id::integer + 6, 1)
    when m.month_id between 7 and 12 then make_date(p.period_end, m.month_id::integer - 6, 1)
    else null
  end
  from public.bulan b
  join public.payment pay on pay.payment_id = b.payment_payment_id
  join public.period p on p.period_id = pay.period_period_id
  join public.month m on m.month_id = b.month_month_id
  where b.bulan_id = p_bulan_id
$$;

create or replace function private.prevent_future_dummy_monthly_payment()
returns trigger
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_due_month date;
begin
  if new.billing_type <> 'BULAN' then
    return new;
  end if;

  v_due_month := private.monthly_bill_due_month(new.billing_id);

  if v_due_month is not null
     and v_due_month > date_trunc('month', current_date)::date then
    raise exception 'Tagihan ini belum bisa dibayar. Status: Akan datang'
      using errcode = '22023';
  end if;

  return new;
end;
$$;

drop trigger if exists prevent_future_dummy_monthly_payment_trg
  on private.dummy_payment_sessions;

create trigger prevent_future_dummy_monthly_payment_trg
before insert on private.dummy_payment_sessions
for each row
execute function private.prevent_future_dummy_monthly_payment();

create or replace function private.prevent_student_mark_future_monthly_paid()
returns trigger
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_due_month date;
begin
  if old.bulan_status
     or not new.bulan_status
     or new.user_user_id is not null then
    return new;
  end if;

  v_due_month := private.monthly_bill_due_month(new.bulan_id);

  if v_due_month is not null
     and v_due_month > date_trunc('month', current_date)::date then
    raise exception 'Tagihan ini belum bisa dibayar. Status: Akan datang'
      using errcode = '22023';
  end if;

  return new;
end;
$$;

drop trigger if exists prevent_student_mark_future_monthly_paid_trg
  on public.bulan;

create trigger prevent_student_mark_future_monthly_paid_trg
before update of bulan_status on public.bulan
for each row
when (old.bulan_status is distinct from new.bulan_status)
execute function private.prevent_student_mark_future_monthly_paid();

commit;
