begin;

-- This is deliberately a simulation. The table lives in the private schema
-- and can only be accessed through the two student-scoped RPC functions below.
create sequence if not exists private.dummy_va_number_seq start with 100001;

create table if not exists private.dummy_payment_sessions (
  session_id uuid primary key default gen_random_uuid(),
  student_id bigint not null references public.student(student_id) on delete cascade,
  billing_type text not null check (billing_type in ('BULAN', 'BEBAS')),
  billing_id bigint not null,
  bank_code text not null check (bank_code in ('BRI', 'BNI', 'BCA', 'MANDIRI')),
  va_number text not null unique check (va_number ~ '^[0-9]{16}$'),
  amount numeric(14, 2) not null check (amount > 0),
  status text not null default 'PENDING'
    check (status in ('PENDING', 'PAID', 'CANCELLED', 'EXPIRED')),
  receipt_number text,
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  completed_at timestamptz
);

create index if not exists dummy_payment_sessions_student_idx
  on private.dummy_payment_sessions(student_id, created_at desc);
create index if not exists dummy_payment_sessions_bill_idx
  on private.dummy_payment_sessions(student_id, billing_type, billing_id);

revoke all on table private.dummy_payment_sessions from public, anon, authenticated;
revoke all on sequence private.dummy_va_number_seq from public, anon, authenticated;

create or replace function private.current_student_id()
returns bigint
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select student_id
  from public.student
  where auth_user_id = auth.uid()
    and student_status
  limit 1
$$;

create or replace function public.student_create_dummy_payment(
  p_billing_type text,
  p_billing_id bigint,
  p_bank_code text
)
returns jsonb
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_student_id bigint := private.current_student_id();
  v_billing_type text := upper(btrim(coalesce(p_billing_type, '')));
  v_bank_code text := upper(btrim(coalesce(p_bank_code, '')));
  v_amount numeric(14, 2);
  v_prefix text;
  v_suffix_length integer;
  v_sequence bigint;
  v_va_number text;
  v_session_id uuid;
  v_expires_at timestamptz := now() + interval '24 hours';
begin
  if auth.uid() is null or v_student_id is null then
    raise exception 'Akun siswa aktif tidak ditemukan' using errcode = '42501';
  end if;
  if p_billing_id is null or p_billing_id <= 0 then
    raise exception 'Tagihan tidak valid' using errcode = '22023';
  end if;
  if v_billing_type not in ('BULAN', 'BEBAS') then
    raise exception 'Jenis tagihan tidak valid' using errcode = '22023';
  end if;
  if v_bank_code not in ('BRI', 'BNI', 'BCA', 'MANDIRI') then
    raise exception 'Bank tidak didukung' using errcode = '22023';
  end if;

  if v_billing_type = 'BULAN' then
    select b.bulan_bill
    into v_amount
    from public.bulan b
    where b.bulan_id = p_billing_id
      and b.student_student_id = v_student_id
      and not b.bulan_status
    for update;
  else
    select greatest(b.bebas_bill - b.bebas_total_pay, 0)
    into v_amount
    from public.bebas b
    where b.bebas_id = p_billing_id
      and b.student_student_id = v_student_id
      and b.bebas_bill > b.bebas_total_pay
    for update;
  end if;

  if v_amount is null then
    raise exception 'Tagihan tidak ditemukan, sudah lunas, atau bukan milik siswa ini'
      using errcode = 'P0002';
  end if;
  if v_amount <= 0 then
    raise exception 'Nominal tagihan harus lebih dari 0' using errcode = '22023';
  end if;

  update private.dummy_payment_sessions s
  set status = case when s.expires_at <= now() then 'EXPIRED' else 'CANCELLED' end
  where s.student_id = v_student_id
    and s.billing_type = v_billing_type
    and s.billing_id = p_billing_id
    and s.status = 'PENDING';

  v_prefix := case v_bank_code
    when 'BRI' then '88810'
    when 'BNI' then '8808'
    when 'BCA' then '3901'
    when 'MANDIRI' then '70012'
  end;
  v_suffix_length := 16 - length(v_prefix);
  v_sequence := nextval('private.dummy_va_number_seq');
  v_va_number := v_prefix || right(lpad(v_sequence::text, v_suffix_length, '0'), v_suffix_length);

  insert into private.dummy_payment_sessions (
    student_id,
    billing_type,
    billing_id,
    bank_code,
    va_number,
    amount,
    expires_at
  ) values (
    v_student_id,
    v_billing_type,
    p_billing_id,
    v_bank_code,
    v_va_number,
    v_amount,
    v_expires_at
  )
  returning session_id into v_session_id;

  return jsonb_build_object(
    'session_id', v_session_id,
    'billing_type', v_billing_type,
    'billing_id', p_billing_id,
    'bank_code', v_bank_code,
    'va_number', v_va_number,
    'amount', v_amount,
    'status', 'PENDING',
    'expires_at', v_expires_at
  );
end
$$;

comment on function public.student_create_dummy_payment(text, bigint, text) is
  'Creates a simulated VA for a bill owned by the currently authenticated student.';

create or replace function public.student_complete_dummy_payment(p_session_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_student_id bigint := private.current_student_id();
  v_session private.dummy_payment_sessions%rowtype;
  v_amount numeric(14, 2);
  v_receipt text;
  v_free_payment_id bigint;
begin
  if auth.uid() is null or v_student_id is null then
    raise exception 'Akun siswa aktif tidak ditemukan' using errcode = '42501';
  end if;

  select s.*
  into v_session
  from private.dummy_payment_sessions s
  where s.session_id = p_session_id
    and s.student_id = v_student_id
  for update;

  if not found then
    raise exception 'Sesi pembayaran tidak ditemukan' using errcode = 'P0002';
  end if;
  if v_session.status = 'PAID' then
    return jsonb_build_object(
      'session_id', v_session.session_id,
      'status', v_session.status,
      'receipt_number', v_session.receipt_number,
      'amount', v_session.amount
    );
  end if;
  if v_session.status <> 'PENDING' then
    raise exception 'Sesi pembayaran sudah tidak aktif' using errcode = '22023';
  end if;
  if v_session.expires_at <= now() then
    update private.dummy_payment_sessions
    set status = 'EXPIRED'
    where session_id = v_session.session_id;
    return jsonb_build_object(
      'session_id', v_session.session_id,
      'status', 'EXPIRED',
      'amount', v_session.amount
    );
  end if;

  if v_session.billing_type = 'BULAN' then
    select b.bulan_bill
    into v_amount
    from public.bulan b
    where b.bulan_id = v_session.billing_id
      and b.student_student_id = v_student_id
      and not b.bulan_status
    for update;

    if v_amount is null then
      raise exception 'Tagihan sudah lunas atau tidak ditemukan' using errcode = 'P0002';
    end if;
    if v_amount <> v_session.amount then
      raise exception 'Nominal tagihan berubah. Buat ulang nomor VA.' using errcode = '22023';
    end if;

    v_receipt := private.next_receipt_number();
    update public.bulan
    set bulan_status = true,
        bulan_number_pay = v_receipt,
        bulan_date_pay = current_date,
        user_user_id = null,
        bulan_last_update = now()
    where bulan_id = v_session.billing_id;

    insert into public.log_trx (student_student_id, bulan_bulan_id)
    values (v_student_id, v_session.billing_id);
  else
    select greatest(b.bebas_bill - b.bebas_total_pay, 0)
    into v_amount
    from public.bebas b
    where b.bebas_id = v_session.billing_id
      and b.student_student_id = v_student_id
      and b.bebas_bill > b.bebas_total_pay
    for update;

    if v_amount is null or v_amount <= 0 then
      raise exception 'Tagihan sudah lunas atau tidak ditemukan' using errcode = 'P0002';
    end if;
    if v_amount <> v_session.amount then
      raise exception 'Sisa tagihan berubah. Buat ulang nomor VA.' using errcode = '22023';
    end if;

    v_receipt := private.next_receipt_number();
    insert into public.bebas_pay (
      bebas_bebas_id,
      bebas_pay_number,
      bebas_pay_bill,
      bebas_pay_desc,
      user_user_id,
      bebas_pay_input_date
    ) values (
      v_session.billing_id,
      v_receipt,
      v_amount,
      'SIMULASI VA ' || v_session.bank_code,
      null,
      current_date
    )
    returning bebas_pay_id into v_free_payment_id;

    update public.bebas
    set bebas_total_pay = bebas_total_pay + v_amount,
        bebas_last_update = now()
    where bebas_id = v_session.billing_id;

    insert into public.log_trx (student_student_id, bebas_pay_bebas_pay_id)
    values (v_student_id, v_free_payment_id);
  end if;

  update private.dummy_payment_sessions
  set status = 'PAID',
      receipt_number = v_receipt,
      completed_at = now()
  where session_id = v_session.session_id;

  perform private.write_log(
    'CREATE',
    'Pembayaran Dummy Siswa',
    'Siswa ID:' || v_student_id || '; ' || v_session.billing_type ||
      ' ID:' || v_session.billing_id || '; Bank:' || v_session.bank_code ||
      '; Kwitansi:' || v_receipt,
    null
  );

  return jsonb_build_object(
    'session_id', v_session.session_id,
    'status', 'PAID',
    'receipt_number', v_receipt,
    'amount', v_amount
  );
end
$$;

comment on function public.student_complete_dummy_payment(uuid) is
  'Marks a simulated VA session as paid and settles only the current student bill.';

revoke all on function private.current_student_id() from public;
revoke all on function public.student_create_dummy_payment(text, bigint, text) from public;
revoke all on function public.student_complete_dummy_payment(uuid) from public;
grant execute on function public.student_create_dummy_payment(text, bigint, text) to authenticated;
grant execute on function public.student_complete_dummy_payment(uuid) to authenticated;

commit;
