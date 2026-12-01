begin;

-- The first migration intentionally exposed only the public/bootstrap and
-- student flows.  This migration completes the authenticated admin backend so
-- every Flutter page can use persisted data instead of in-memory demo rows.

create unique index if not exists class_name_unique_idx
  on public.class (lower(class_name));
create unique index if not exists majors_name_unique_idx
  on public.majors (lower(majors_name));
create unique index if not exists pos_name_unique_idx
  on public.pos (lower(pos_name));
create unique index if not exists period_year_unique_idx
  on public.period (period_start, period_end);
create unique index if not exists bulan_assignment_unique_idx
  on public.bulan (student_student_id, payment_payment_id, month_month_id);
create unique index if not exists bebas_assignment_unique_idx
  on public.bebas (student_student_id, payment_payment_id);

create or replace function private.current_admin_id()
returns bigint
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select u.user_id
  from public.users u
  join public.user_roles r on r.role_id = u.user_role_role_id
  where u.auth_user_id = auth.uid()
    and not u.user_is_deleted
    and r.role_name in ('SUPERUSER', 'USER')
  limit 1
$$;

create or replace function private.require_staff()
returns bigint
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id bigint;
begin
  v_user_id := private.current_admin_id();
  if v_user_id is null then
    raise exception 'Akses admin diperlukan' using errcode = '42501';
  end if;
  return v_user_id;
end
$$;

create or replace function private.require_superuser()
returns bigint
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id bigint;
begin
  v_user_id := private.require_staff();
  if private.current_admin_role() <> 'SUPERUSER' then
    raise exception 'Akses SUPERUSER diperlukan' using errcode = '42501';
  end if;
  return v_user_id;
end
$$;

create or replace function private.write_log(
  p_action text,
  p_module text,
  p_info text,
  p_user_id bigint default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.logs (log_action, log_module, log_info, user_id)
  values (
    p_action,
    p_module,
    p_info,
    coalesce(p_user_id, private.current_admin_id())
  );
end
$$;

create or replace function private.next_receipt_number()
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_month integer := extract(month from current_date)::integer;
  v_year integer := extract(year from current_date)::integer;
  v_number integer;
begin
  perform pg_advisory_xact_lock(v_year, v_month);
  select coalesce(max(nullif(regexp_replace(letter_number, '[^0-9]', '', 'g'), '')::integer), 0) + 1
  into v_number
  from public.letter
  where letter_month = v_month and letter_year = v_year;

  insert into public.letter (letter_number, letter_month, letter_year)
  values (lpad(v_number::text, 5, '0'), v_month, v_year);

  return v_year::text || lpad(v_month::text, 2, '0') || lpad(v_number::text, 5, '0');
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
  v_user_id bigint;
  v_role text;
  v_payment_id bigint;
  v_start date;
  v_end date;
  v_period_id bigint;
  v_class_id bigint;
  v_result jsonb;
begin
  v_user_id := private.require_staff();
  v_role := private.current_admin_role();

  case p_resource
    when 'dashboard' then
      select jsonb_build_object(
        'income_today',
          coalesce((select sum(bulan_bill) from public.bulan where bulan_status and bulan_date_pay = current_date), 0) +
          coalesce((select sum(bebas_pay_bill) from public.bebas_pay where bebas_pay_input_date = current_date), 0) +
          coalesce((select sum(debit_value) from public.debit where debit_date = current_date), 0),
        'expense_today', coalesce((select sum(kredit_value) from public.kredit where kredit_date = current_date), 0),
        'active_students', (select count(*) from public.student where student_status),
        'information', coalesce((
          select jsonb_agg(jsonb_build_object(
            'information_id', information_id,
            'information_title', information_title,
            'information_desc', information_desc,
            'information_img', information_img
          ) order by information_input_date desc)
          from public.information where information_publish
        ), '[]'::jsonb),
        'holidays', coalesce((
          select jsonb_agg(jsonb_build_object('id', id, 'date', date, 'info', info) order by date)
          from public.holiday
          where date >= date_trunc('year', current_date)::date - interval '1 year'
        ), '[]'::jsonb),
        'recent_transactions', coalesce((
          select jsonb_agg(to_jsonb(t) order by t.payment_date desc, t.id desc)
          from (
            select b.bulan_id as id, b.bulan_date_pay as payment_date,
              s.student_full_name, po.pos_name || ' ' || m.month_name as description,
              b.bulan_bill as amount, b.bulan_number_pay as receipt_number
            from public.bulan b
            join public.student s on s.student_id = b.student_student_id
            join public.payment p on p.payment_id = b.payment_payment_id
            join public.pos po on po.pos_id = p.pos_pos_id
            join public.month m on m.month_id = b.month_month_id
            where b.bulan_status
            union all
            select bp.bebas_pay_id, bp.bebas_pay_input_date,
              s.student_full_name, po.pos_name || coalesce(' - ' || nullif(bp.bebas_pay_desc, ''), ''),
              bp.bebas_pay_bill, bp.bebas_pay_number
            from public.bebas_pay bp
            join public.bebas bf on bf.bebas_id = bp.bebas_bebas_id
            join public.student s on s.student_id = bf.student_student_id
            join public.payment p on p.payment_id = bf.payment_payment_id
            join public.pos po on po.pos_id = p.pos_pos_id
            order by payment_date desc, id desc
            limit 5
          ) t
        ), '[]'::jsonb)
      ) into v_result;

    when 'periods' then
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.period_start desc), '[]'::jsonb))
      into v_result
      from (
        select period_id, period_start, period_end, period_status
        from public.period
      ) x;

    when 'classes' then
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.class_name), '[]'::jsonb))
      into v_result
      from (select class_id, class_name from public.class) x;

    when 'majors' then
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.majors_name), '[]'::jsonb))
      into v_result
      from (select majors_id, majors_name, majors_short_name from public.majors) x;

    when 'positions' then
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.pos_name), '[]'::jsonb))
      into v_result
      from (select pos_id, pos_name, pos_description from public.pos) x;

    when 'payments' then
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.period_start desc, x.pos_name), '[]'::jsonb))
      into v_result
      from (
        select p.payment_id, p.payment_type, p.period_period_id as period_id,
          p.pos_pos_id as pos_id, po.pos_name, pe.period_start, pe.period_end,
          concat(po.pos_name, ' ', pe.period_start, '/', pe.period_end) as payment_name
        from public.payment p
        join public.pos po on po.pos_id = p.pos_pos_id
        join public.period pe on pe.period_id = p.period_period_id
      ) x;

    when 'months' then
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.month_id), '[]'::jsonb))
      into v_result
      from (select month_id, month_name from public.month) x;

    when 'students' then
      select jsonb_build_object('items', coalesce(jsonb_agg(private.student_json(s.student_id, false) order by s.student_full_name), '[]'::jsonb))
      into v_result
      from public.student s
      where (not (p_filters ? 'class_id') or s.class_class_id = (p_filters ->> 'class_id')::bigint)
        and (not (p_filters ? 'active') or s.student_status = (p_filters ->> 'active')::boolean);

    when 'expenses' then
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.kredit_date desc, x.kredit_id desc), '[]'::jsonb))
      into v_result
      from (
        select k.kredit_id, k.kredit_date, k.kredit_desc, k.kredit_value,
          coalesce(u.user_full_name, '-') as author
        from public.kredit k left join public.users u on u.user_id = k.user_user_id
      ) x;

    when 'income' then
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.debit_date desc, x.debit_id desc), '[]'::jsonb))
      into v_result
      from (
        select d.debit_id, d.debit_date, d.debit_desc, d.debit_value,
          coalesce(u.user_full_name, '-') as author
        from public.debit d left join public.users u on u.user_id = d.user_user_id
      ) x;

    when 'information' then
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.information_input_date desc), '[]'::jsonb))
      into v_result
      from (
        select i.information_id, i.information_title, i.information_desc,
          i.information_img, i.information_publish, i.information_input_date,
          coalesce(u.user_full_name, '-') as author
        from public.information i left join public.users u on u.user_id = i.user_user_id
      ) x;

    when 'settings' then
      select jsonb_build_object(
        'settings', coalesce(jsonb_object_agg(setting_name,
          case when setting_name = 'setting_pass_sms' and coalesce(setting_value, '') <> '' then '********' else coalesce(setting_value, '') end
        ), '{}'::jsonb)
      ) into v_result
      from public.setting;

    when 'users' then
      perform private.require_superuser();
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.user_full_name), '[]'::jsonb))
      into v_result
      from (
        select u.user_id, u.user_email, u.user_full_name, u.user_description,
          u.user_image, r.role_name, not u.user_is_deleted as is_active,
          u.auth_user_id is not null as auth_linked
        from public.users u
        join public.user_roles r on r.role_id = u.user_role_role_id
      ) x;

    when 'logs' then
      perform private.require_superuser();
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.log_date desc), '[]'::jsonb))
      into v_result
      from (
        select l.log_id, l.log_date, l.log_module, l.log_action, l.log_info,
          coalesce(u.user_full_name, '-') as author
        from public.logs l left join public.users u on u.user_id = l.user_id
        order by l.log_date desc
        limit 500
      ) x;

    when 'holidays' then
      perform private.require_superuser();
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.date desc), '[]'::jsonb))
      into v_result
      from (select id, year, date, info from public.holiday) x;

    when 'profile' then
      select to_jsonb(x) into v_result
      from (
        select u.user_id, u.user_email, u.user_full_name, u.user_description,
          u.user_image, r.role_name
        from public.users u
        join public.user_roles r on r.role_id = u.user_role_role_id
        where u.user_id = v_user_id
      ) x;

    when 'tariffs' then
      perform private.require_superuser();
      v_payment_id := (p_filters ->> 'payment_id')::bigint;
      select jsonb_build_object(
        'payment', (
          select jsonb_build_object(
            'payment_id', p.payment_id,
            'payment_type', p.payment_type,
            'payment_name', concat(po.pos_name, ' ', pe.period_start, '/', pe.period_end)
          )
          from public.payment p
          join public.pos po on po.pos_id = p.pos_pos_id
          join public.period pe on pe.period_id = p.period_period_id
          where p.payment_id = v_payment_id
        ),
        'items', case
          when (select payment_type from public.payment where payment_id = v_payment_id) = 'BULAN' then coalesce((
            select jsonb_agg(to_jsonb(x) order by x.student_full_name)
            from (
              select s.student_id, s.student_nis, s.student_full_name,
                c.class_name, b.payment_payment_id as payment_id,
                jsonb_agg(jsonb_build_object(
                  'bulan_id', b.bulan_id,
                  'month_id', b.month_month_id,
                  'month_name', m.month_name,
                  'amount', b.bulan_bill,
                  'is_paid', b.bulan_status
                ) order by m.month_id) as amounts,
                sum(b.bulan_bill) as total
              from public.bulan b
              join public.student s on s.student_id = b.student_student_id
              left join public.class c on c.class_id = s.class_class_id
              join public.month m on m.month_id = b.month_month_id
              where b.payment_payment_id = v_payment_id
              group by s.student_id, s.student_nis, s.student_full_name, c.class_name, b.payment_payment_id
            ) x
          ), '[]'::jsonb)
          else coalesce((
            select jsonb_agg(to_jsonb(x) order by x.student_full_name)
            from (
              select s.student_id, s.student_nis, s.student_full_name,
                c.class_name, bf.payment_payment_id as payment_id,
                bf.bebas_id, bf.bebas_bill as total,
                bf.bebas_total_pay as paid
              from public.bebas bf
              join public.student s on s.student_id = bf.student_student_id
              left join public.class c on c.class_id = s.class_class_id
              where bf.payment_payment_id = v_payment_id
            ) x
          ), '[]'::jsonb)
        end
      ) into v_result;

    when 'installments' then
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.bebas_pay_input_date desc, x.bebas_pay_id desc), '[]'::jsonb))
      into v_result
      from (
        select bp.bebas_pay_id, bp.bebas_bebas_id as bebas_id,
          bp.bebas_pay_number, bp.bebas_pay_bill, bp.bebas_pay_desc,
          bp.bebas_pay_input_date, coalesce(u.user_full_name, '-') as author
        from public.bebas_pay bp
        left join public.users u on u.user_id = bp.user_user_id
        where bp.bebas_bebas_id = (p_filters ->> 'bebas_id')::bigint
      ) x;

    when 'financial_report' then
      v_start := coalesce(nullif(p_filters ->> 'start_date', '')::date, current_date);
      v_end := coalesce(nullif(p_filters ->> 'end_date', '')::date, current_date);
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.entry_date desc, x.entry_type), '[]'::jsonb))
      into v_result
      from (
        select b.bulan_number_pay as code, s.student_full_name as student_name,
          c.class_name, b.bulan_date_pay as entry_date, b.bulan_bill as income,
          0::numeric as expense, po.pos_name || ' ' || m.month_name as description,
          'Bulanan'::text as entry_type
        from public.bulan b
        join public.student s on s.student_id = b.student_student_id
        left join public.class c on c.class_id = s.class_class_id
        join public.payment p on p.payment_id = b.payment_payment_id
        join public.pos po on po.pos_id = p.pos_pos_id
        join public.month m on m.month_id = b.month_month_id
        where b.bulan_status and b.bulan_date_pay between v_start and v_end
        union all
        select bp.bebas_pay_number, s.student_full_name, c.class_name,
          bp.bebas_pay_input_date, bp.bebas_pay_bill, 0,
          po.pos_name || coalesce(' - ' || nullif(bp.bebas_pay_desc, ''), ''), 'Bebas'
        from public.bebas_pay bp
        join public.bebas bf on bf.bebas_id = bp.bebas_bebas_id
        join public.student s on s.student_id = bf.student_student_id
        left join public.class c on c.class_id = s.class_class_id
        join public.payment p on p.payment_id = bf.payment_payment_id
        join public.pos po on po.pos_id = p.pos_pos_id
        where bp.bebas_pay_input_date between v_start and v_end
        union all
        select 'DEBIT-' || d.debit_id, null, null, d.debit_date,
          d.debit_value, 0, d.debit_desc, 'Pemasukan'
        from public.debit d where d.debit_date between v_start and v_end
        union all
        select 'KREDIT-' || k.kredit_id, null, null, k.kredit_date,
          0, k.kredit_value, k.kredit_desc, 'Pengeluaran'
        from public.kredit k where k.kredit_date between v_start and v_end
      ) x;

    when 'recap' then
      v_period_id := (p_filters ->> 'period_id')::bigint;
      v_class_id := (p_filters ->> 'class_id')::bigint;
      select jsonb_build_object('items', coalesce(jsonb_agg(to_jsonb(x) order by x.student_full_name), '[]'::jsonb))
      into v_result
      from (
        select s.student_id, s.student_nis, s.student_full_name, c.class_name,
          coalesce((
            select jsonb_agg(jsonb_build_object(
              'month_id', m.month_id,
              'month_name', m.month_name,
              'remaining', greatest(b.bulan_bill - case when b.bulan_status then b.bulan_bill else 0 end, 0)
            ) order by m.month_id)
            from public.bulan b
            join public.payment p on p.payment_id = b.payment_payment_id
            join public.month m on m.month_id = b.month_month_id
            where b.student_student_id = s.student_id and p.period_period_id = v_period_id
          ), '[]'::jsonb) as monthly,
          coalesce((
            select sum(greatest(bf.bebas_bill - bf.bebas_total_pay, 0))
            from public.bebas bf
            join public.payment p on p.payment_id = bf.payment_payment_id
            where bf.student_student_id = s.student_id and p.period_period_id = v_period_id
          ), 0) as free_remaining
        from public.student s
        left join public.class c on c.class_id = s.class_class_id
        where s.class_class_id = v_class_id
      ) x;

    when 'backup_summary' then
      perform private.require_superuser();
      select jsonb_build_object(
        'generated_at', now(),
        'tables', jsonb_build_object(
          'users', (select count(*) from public.users),
          'classes', (select count(*) from public.class),
          'majors', (select count(*) from public.majors),
          'students', (select count(*) from public.student),
          'periods', (select count(*) from public.period),
          'positions', (select count(*) from public.pos),
          'payments', (select count(*) from public.payment),
          'monthly_bills', (select count(*) from public.bulan),
          'free_bills', (select count(*) from public.bebas),
          'free_payments', (select count(*) from public.bebas_pay),
          'expenses', (select count(*) from public.kredit),
          'income', (select count(*) from public.debit),
          'information', (select count(*) from public.information),
          'holidays', (select count(*) from public.holiday),
          'logs', (select count(*) from public.logs)
        )
      ) into v_result;

    else
      raise exception 'Resource tidak dikenal: %', p_resource using errcode = '22023';
  end case;

  return coalesce(v_result, '{}'::jsonb);
end
$$;

create or replace function public.admin_mutate(
  p_action text,
  p_payload jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id bigint;
  v_id bigint;
  v_student_id bigint;
  v_payment_id bigint;
  v_payment_type text;
  v_receipt text;
  v_amount numeric;
  v_remaining numeric;
  v_item jsonb;
  v_index integer;
  v_month_count integer;
begin
  v_user_id := private.require_staff();

  case p_action
    when 'save_period' then
      perform private.require_superuser();
      v_id := nullif(p_payload ->> 'period_id', '')::bigint;
      if (p_payload ->> 'period_start')::integer >= (p_payload ->> 'period_end')::integer then
        raise exception 'Tahun selesai harus lebih besar dari tahun mulai';
      end if;
      if coalesce((p_payload ->> 'period_status')::boolean, false) then
        update public.period set period_status = false where period_id is distinct from v_id;
      end if;
      if v_id is null then
        insert into public.period (period_start, period_end, period_status)
        values ((p_payload ->> 'period_start')::integer, (p_payload ->> 'period_end')::integer,
          coalesce((p_payload ->> 'period_status')::boolean, false))
        returning period_id into v_id;
        perform private.write_log('CREATE', 'Tahun Pelajaran', 'ID:' || v_id, v_user_id);
      else
        update public.period set
          period_start = (p_payload ->> 'period_start')::integer,
          period_end = (p_payload ->> 'period_end')::integer,
          period_status = coalesce((p_payload ->> 'period_status')::boolean, false)
        where period_id = v_id;
        perform private.write_log('UPDATE', 'Tahun Pelajaran', 'ID:' || v_id, v_user_id);
      end if;

    when 'activate_period' then
      perform private.require_superuser();
      v_id := (p_payload ->> 'period_id')::bigint;
      update public.period set period_status = (period_id = v_id);
      perform private.write_log('UPDATE', 'Tahun Pelajaran', 'Aktifkan ID:' || v_id, v_user_id);

    when 'delete_period' then
      perform private.require_superuser();
      v_id := (p_payload ->> 'period_id')::bigint;
      if exists (select 1 from public.payment where period_period_id = v_id) then
        raise exception 'Periode sudah dipakai jenis pembayaran dan tidak dapat dihapus';
      end if;
      delete from public.period where period_id = v_id;
      perform private.write_log('DELETE', 'Tahun Pelajaran', 'ID:' || v_id, v_user_id);

    when 'save_class' then
      perform private.require_superuser();
      v_id := nullif(p_payload ->> 'class_id', '')::bigint;
      if nullif(btrim(p_payload ->> 'class_name'), '') is null then raise exception 'Nama kelas wajib diisi'; end if;
      if v_id is null then
        insert into public.class (class_name) values (btrim(p_payload ->> 'class_name')) returning class_id into v_id;
        perform private.write_log('CREATE', 'Kelas', 'ID:' || v_id, v_user_id);
      else
        update public.class set class_name = btrim(p_payload ->> 'class_name') where class_id = v_id;
        perform private.write_log('UPDATE', 'Kelas', 'ID:' || v_id, v_user_id);
      end if;

    when 'batch_classes' then
      perform private.require_superuser();
      for v_item in select value from jsonb_array_elements(p_payload -> 'items') loop
        if nullif(btrim(v_item ->> 'class_name'), '') is not null then
          insert into public.class (class_name) values (btrim(v_item ->> 'class_name')) on conflict do nothing;
        end if;
      end loop;
      perform private.write_log('CREATE', 'Kelas', 'Tambah batch kelas', v_user_id);

    when 'delete_class' then
      perform private.require_superuser();
      v_id := (p_payload ->> 'class_id')::bigint;
      if exists (select 1 from public.student where class_class_id = v_id) then raise exception 'Kelas masih dipakai siswa'; end if;
      delete from public.class where class_id = v_id;
      perform private.write_log('DELETE', 'Kelas', 'ID:' || v_id, v_user_id);

    when 'save_major' then
      perform private.require_superuser();
      v_id := nullif(p_payload ->> 'majors_id', '')::bigint;
      if nullif(btrim(p_payload ->> 'majors_name'), '') is null then raise exception 'Nama program wajib diisi'; end if;
      if v_id is null then
        insert into public.majors (majors_name, majors_short_name)
        values (btrim(p_payload ->> 'majors_name'), nullif(btrim(p_payload ->> 'majors_short_name'), ''))
        returning majors_id into v_id;
        perform private.write_log('CREATE', 'Program Keahlian', 'ID:' || v_id, v_user_id);
      else
        update public.majors set majors_name = btrim(p_payload ->> 'majors_name'),
          majors_short_name = nullif(btrim(p_payload ->> 'majors_short_name'), '') where majors_id = v_id;
        perform private.write_log('UPDATE', 'Program Keahlian', 'ID:' || v_id, v_user_id);
      end if;

    when 'batch_majors' then
      perform private.require_superuser();
      for v_item in select value from jsonb_array_elements(p_payload -> 'items') loop
        if nullif(btrim(v_item ->> 'majors_name'), '') is not null then
          insert into public.majors (majors_name, majors_short_name)
          values (btrim(v_item ->> 'majors_name'), nullif(btrim(v_item ->> 'majors_short_name'), '')) on conflict do nothing;
        end if;
      end loop;
      perform private.write_log('CREATE', 'Program Keahlian', 'Tambah batch program', v_user_id);

    when 'delete_major' then
      perform private.require_superuser();
      v_id := (p_payload ->> 'majors_id')::bigint;
      if exists (select 1 from public.student where majors_majors_id = v_id) then raise exception 'Program masih dipakai siswa'; end if;
      delete from public.majors where majors_id = v_id;
      perform private.write_log('DELETE', 'Program Keahlian', 'ID:' || v_id, v_user_id);

    when 'save_position' then
      perform private.require_superuser();
      v_id := nullif(p_payload ->> 'pos_id', '')::bigint;
      if nullif(btrim(p_payload ->> 'pos_name'), '') is null then raise exception 'Nama POS wajib diisi'; end if;
      if v_id is null then
        insert into public.pos (pos_name, pos_description)
        values (btrim(p_payload ->> 'pos_name'), nullif(btrim(p_payload ->> 'pos_description'), '')) returning pos_id into v_id;
        perform private.write_log('CREATE', 'POS Keuangan', 'ID:' || v_id, v_user_id);
      else
        update public.pos set pos_name = btrim(p_payload ->> 'pos_name'),
          pos_description = nullif(btrim(p_payload ->> 'pos_description'), '') where pos_id = v_id;
        perform private.write_log('UPDATE', 'POS Keuangan', 'ID:' || v_id, v_user_id);
      end if;

    when 'batch_positions' then
      perform private.require_superuser();
      for v_item in select value from jsonb_array_elements(p_payload -> 'items') loop
        if nullif(btrim(v_item ->> 'pos_name'), '') is not null then
          insert into public.pos (pos_name, pos_description)
          values (btrim(v_item ->> 'pos_name'), nullif(btrim(v_item ->> 'pos_description'), '')) on conflict do nothing;
        end if;
      end loop;
      perform private.write_log('CREATE', 'POS Keuangan', 'Tambah batch POS', v_user_id);

    when 'delete_position' then
      perform private.require_superuser();
      v_id := (p_payload ->> 'pos_id')::bigint;
      if exists (select 1 from public.payment where pos_pos_id = v_id) then raise exception 'POS sudah dipakai jenis pembayaran'; end if;
      delete from public.pos where pos_id = v_id;
      perform private.write_log('DELETE', 'POS Keuangan', 'ID:' || v_id, v_user_id);

    when 'save_payment' then
      perform private.require_superuser();
      v_id := nullif(p_payload ->> 'payment_id', '')::bigint;
      v_payment_type := upper(p_payload ->> 'payment_type');
      if v_payment_type not in ('BULAN', 'BEBAS') then raise exception 'Tipe pembayaran tidak valid'; end if;
      if v_id is null then
        insert into public.payment (payment_type, period_period_id, pos_pos_id)
        values (v_payment_type, (p_payload ->> 'period_id')::bigint, (p_payload ->> 'pos_id')::bigint)
        returning payment_id into v_id;
        perform private.write_log('CREATE', 'Jenis Pembayaran', 'ID:' || v_id, v_user_id);
      else
        update public.payment set payment_type = v_payment_type,
          period_period_id = (p_payload ->> 'period_id')::bigint,
          pos_pos_id = (p_payload ->> 'pos_id')::bigint,
          payment_last_update = now() where payment_id = v_id;
        perform private.write_log('UPDATE', 'Jenis Pembayaran', 'ID:' || v_id, v_user_id);
      end if;

    when 'delete_payment' then
      perform private.require_superuser();
      v_id := (p_payload ->> 'payment_id')::bigint;
      if exists (select 1 from public.bulan where payment_payment_id = v_id)
        or exists (select 1 from public.bebas where payment_payment_id = v_id) then
        raise exception 'Jenis pembayaran sudah memiliki assignment';
      end if;
      delete from public.payment where payment_id = v_id;
      perform private.write_log('DELETE', 'Jenis Pembayaran', 'ID:' || v_id, v_user_id);

    when 'assign_tariff' then
      perform private.require_superuser();
      v_payment_id := (p_payload ->> 'payment_id')::bigint;
      select payment_type into v_payment_type from public.payment where payment_id = v_payment_id;
      if v_payment_type is null then raise exception 'Jenis pembayaran tidak ditemukan'; end if;
      for v_student_id in select value::text::bigint from jsonb_array_elements(p_payload -> 'student_ids') loop
        if v_payment_type = 'BULAN' then
          if exists (select 1 from public.bulan where student_student_id = v_student_id and payment_payment_id = v_payment_id) then
            raise exception 'Siswa sudah memiliki assignment pembayaran ini';
          end if;
          v_month_count := jsonb_array_length(p_payload -> 'amounts');
          if v_month_count <> 12 then raise exception 'Nominal 12 bulan wajib lengkap'; end if;
          for v_index in 0..11 loop
            v_amount := (p_payload -> 'amounts' ->> v_index)::numeric;
            if v_amount < 0 then raise exception 'Nominal tidak boleh negatif'; end if;
            insert into public.bulan (
              student_student_id, payment_payment_id, month_month_id, bulan_bill
            ) values (v_student_id, v_payment_id, v_index + 1, v_amount);
          end loop;
        else
          v_amount := (p_payload ->> 'amount')::numeric;
          if v_amount <= 0 then raise exception 'Nominal harus lebih dari nol'; end if;
          insert into public.bebas (student_student_id, payment_payment_id, bebas_bill)
          values (v_student_id, v_payment_id, v_amount);
        end if;
      end loop;
      perform private.write_log('CREATE', 'Tarif Pembayaran', 'Payment ID:' || v_payment_id, v_user_id);

    when 'update_tariff' then
      perform private.require_superuser();
      v_payment_id := (p_payload ->> 'payment_id')::bigint;
      v_student_id := (p_payload ->> 'student_id')::bigint;
      select payment_type into v_payment_type from public.payment where payment_id = v_payment_id;
      if v_payment_type = 'BULAN' then
        if jsonb_array_length(p_payload -> 'amounts') <> 12 then raise exception 'Nominal 12 bulan wajib lengkap'; end if;
        for v_index in 0..11 loop
          update public.bulan set bulan_bill = (p_payload -> 'amounts' ->> v_index)::numeric,
            bulan_last_update = now()
          where student_student_id = v_student_id and payment_payment_id = v_payment_id
            and month_month_id = v_index + 1 and not bulan_status;
        end loop;
      else
        update public.bebas set bebas_bill = (p_payload ->> 'amount')::numeric,
          bebas_last_update = now()
        where student_student_id = v_student_id and payment_payment_id = v_payment_id
          and bebas_total_pay = 0;
      end if;
      perform private.write_log('UPDATE', 'Tarif Pembayaran', 'Payment ID:' || v_payment_id || '; Student ID:' || v_student_id, v_user_id);

    when 'delete_tariff' then
      perform private.require_superuser();
      v_payment_id := (p_payload ->> 'payment_id')::bigint;
      v_student_id := (p_payload ->> 'student_id')::bigint;
      select payment_type into v_payment_type from public.payment where payment_id = v_payment_id;
      if v_payment_type = 'BULAN' then
        if exists (select 1 from public.bulan where student_student_id = v_student_id and payment_payment_id = v_payment_id and bulan_status) then
          raise exception 'Assignment memiliki transaksi dan tidak dapat dihapus';
        end if;
        delete from public.bulan where student_student_id = v_student_id and payment_payment_id = v_payment_id;
      else
        if exists (select 1 from public.bebas where student_student_id = v_student_id and payment_payment_id = v_payment_id and bebas_total_pay > 0) then
          raise exception 'Assignment memiliki cicilan dan tidak dapat dihapus';
        end if;
        delete from public.bebas where student_student_id = v_student_id and payment_payment_id = v_payment_id;
      end if;
      perform private.write_log('DELETE', 'Tarif Pembayaran', 'Payment ID:' || v_payment_id || '; Student ID:' || v_student_id, v_user_id);

    when 'graduate_students' then
      perform private.require_superuser();
      update public.student set student_status = false, student_last_update = now()
      where student_id in (select value::text::bigint from jsonb_array_elements(p_payload -> 'student_ids'));
      perform private.write_log('UPDATE', 'Kelulusan', 'Luluskan siswa', v_user_id);

    when 'restore_students' then
      perform private.require_superuser();
      update public.student set student_status = true, student_last_update = now()
      where student_id in (select value::text::bigint from jsonb_array_elements(p_payload -> 'student_ids'));
      perform private.write_log('UPDATE', 'Kelulusan', 'Batalkan kelulusan', v_user_id);

    when 'promote_students' then
      perform private.require_superuser();
      update public.student set class_class_id = (p_payload ->> 'target_class_id')::bigint, student_last_update = now()
      where student_id in (select value::text::bigint from jsonb_array_elements(p_payload -> 'student_ids'));
      perform private.write_log('UPDATE', 'Kenaikan Kelas', 'Kelas tujuan:' || (p_payload ->> 'target_class_id'), v_user_id);

    when 'pay_monthly' then
      v_id := (p_payload ->> 'bulan_id')::bigint;
      if exists (select 1 from public.bulan where bulan_id = v_id and bulan_status) then raise exception 'Tagihan sudah lunas'; end if;
      v_receipt := private.next_receipt_number();
      update public.bulan set bulan_status = true, bulan_number_pay = v_receipt,
        bulan_date_pay = coalesce(nullif(p_payload ->> 'payment_date', '')::date, current_date),
        user_user_id = v_user_id, bulan_last_update = now()
      where bulan_id = v_id returning student_student_id into v_student_id;
      if v_student_id is null then raise exception 'Tagihan tidak ditemukan'; end if;
      insert into public.log_trx (student_student_id, bulan_bulan_id) values (v_student_id, v_id);
      perform private.write_log('CREATE', 'Pembayaran Bulanan', 'Tagihan ID:' || v_id || '; Kwitansi:' || v_receipt, v_user_id);

    when 'cancel_monthly' then
      v_id := (p_payload ->> 'bulan_id')::bigint;
      if not exists (select 1 from public.bulan where bulan_id = v_id and bulan_status) then raise exception 'Tagihan belum dibayar'; end if;
      delete from public.log_trx where bulan_bulan_id = v_id;
      update public.bulan set bulan_status = false, bulan_number_pay = null,
        bulan_date_pay = null, user_user_id = null, bulan_last_update = now()
      where bulan_id = v_id;
      perform private.write_log('DELETE', 'Pembayaran Bulanan', 'Batalkan tagihan ID:' || v_id, v_user_id);

    when 'pay_free' then
      v_id := (p_payload ->> 'bebas_id')::bigint;
      v_amount := (p_payload ->> 'amount')::numeric;
      select greatest(bebas_bill - bebas_total_pay, 0), student_student_id
      into v_remaining, v_student_id from public.bebas where bebas_id = v_id for update;
      if v_remaining is null then raise exception 'Tagihan bebas tidak ditemukan'; end if;
      if v_amount <= 0 or v_amount > v_remaining then raise exception 'Nominal cicilan harus lebih dari 0 dan tidak melebihi sisa'; end if;
      v_receipt := private.next_receipt_number();
      insert into public.bebas_pay (
        bebas_bebas_id, bebas_pay_number, bebas_pay_bill, bebas_pay_desc,
        user_user_id, bebas_pay_input_date
      ) values (
        v_id, v_receipt, v_amount, nullif(btrim(p_payload ->> 'description'), ''),
        v_user_id, coalesce(nullif(p_payload ->> 'payment_date', '')::date, current_date)
      ) returning bebas_pay_id into v_payment_id;
      update public.bebas set bebas_total_pay = bebas_total_pay + v_amount, bebas_last_update = now() where bebas_id = v_id;
      insert into public.log_trx (student_student_id, bebas_pay_bebas_pay_id) values (v_student_id, v_payment_id);
      perform private.write_log('CREATE', 'Pembayaran Bebas', 'Cicilan ID:' || v_payment_id || '; Kwitansi:' || v_receipt, v_user_id);

    when 'delete_free_payment' then
      v_id := (p_payload ->> 'bebas_pay_id')::bigint;
      select bebas_bebas_id, bebas_pay_bill into v_payment_id, v_amount
      from public.bebas_pay where bebas_pay_id = v_id for update;
      if v_payment_id is null then raise exception 'Cicilan tidak ditemukan'; end if;
      delete from public.log_trx where bebas_pay_bebas_pay_id = v_id;
      delete from public.bebas_pay where bebas_pay_id = v_id;
      update public.bebas set bebas_total_pay = greatest(bebas_total_pay - v_amount, 0), bebas_last_update = now()
      where bebas_id = v_payment_id;
      perform private.write_log('DELETE', 'Pembayaran Bebas', 'Cicilan ID:' || v_id, v_user_id);

    when 'save_expense' then
      v_id := nullif(p_payload ->> 'kredit_id', '')::bigint;
      if v_id is null then
        insert into public.kredit (kredit_date, kredit_desc, kredit_value, user_user_id)
        values ((p_payload ->> 'date')::date, btrim(p_payload ->> 'description'), (p_payload ->> 'amount')::numeric, v_user_id)
        returning kredit_id into v_id;
        perform private.write_log('CREATE', 'Pengeluaran', 'ID:' || v_id, v_user_id);
      else
        update public.kredit set kredit_date = (p_payload ->> 'date')::date,
          kredit_desc = btrim(p_payload ->> 'description'), kredit_value = (p_payload ->> 'amount')::numeric,
          user_user_id = v_user_id, kredit_last_update = now() where kredit_id = v_id;
        perform private.write_log('UPDATE', 'Pengeluaran', 'ID:' || v_id, v_user_id);
      end if;

    when 'batch_expenses' then
      for v_item in select value from jsonb_array_elements(p_payload -> 'items') loop
        insert into public.kredit (kredit_date, kredit_desc, kredit_value, user_user_id)
        values ((p_payload ->> 'date')::date, btrim(v_item ->> 'description'), (v_item ->> 'amount')::numeric, v_user_id);
      end loop;
      perform private.write_log('CREATE', 'Pengeluaran', 'Tambah batch', v_user_id);

    when 'delete_expense' then
      v_id := (p_payload ->> 'kredit_id')::bigint;
      delete from public.kredit where kredit_id = v_id;
      perform private.write_log('DELETE', 'Pengeluaran', 'ID:' || v_id, v_user_id);

    when 'save_income' then
      v_id := nullif(p_payload ->> 'debit_id', '')::bigint;
      if v_id is null then
        insert into public.debit (debit_date, debit_desc, debit_value, user_user_id)
        values ((p_payload ->> 'date')::date, btrim(p_payload ->> 'description'), (p_payload ->> 'amount')::numeric, v_user_id)
        returning debit_id into v_id;
        perform private.write_log('CREATE', 'Pemasukan', 'ID:' || v_id, v_user_id);
      else
        update public.debit set debit_date = (p_payload ->> 'date')::date,
          debit_desc = btrim(p_payload ->> 'description'), debit_value = (p_payload ->> 'amount')::numeric,
          user_user_id = v_user_id, debit_last_update = now() where debit_id = v_id;
        perform private.write_log('UPDATE', 'Pemasukan', 'ID:' || v_id, v_user_id);
      end if;

    when 'batch_income' then
      for v_item in select value from jsonb_array_elements(p_payload -> 'items') loop
        insert into public.debit (debit_date, debit_desc, debit_value, user_user_id)
        values ((p_payload ->> 'date')::date, btrim(v_item ->> 'description'), (v_item ->> 'amount')::numeric, v_user_id);
      end loop;
      perform private.write_log('CREATE', 'Pemasukan', 'Tambah batch', v_user_id);

    when 'delete_income' then
      v_id := (p_payload ->> 'debit_id')::bigint;
      delete from public.debit where debit_id = v_id;
      perform private.write_log('DELETE', 'Pemasukan', 'ID:' || v_id, v_user_id);

    when 'save_information' then
      v_id := nullif(p_payload ->> 'information_id', '')::bigint;
      if v_id is null then
        insert into public.information (
          information_title, information_desc, information_img,
          information_publish, user_user_id
        ) values (
          btrim(p_payload ->> 'title'), p_payload ->> 'description',
          nullif(p_payload ->> 'image', ''), coalesce((p_payload ->> 'published')::boolean, false), v_user_id
        ) returning information_id into v_id;
        perform private.write_log('CREATE', 'Informasi', 'ID:' || v_id, v_user_id);
      else
        update public.information set information_title = btrim(p_payload ->> 'title'),
          information_desc = p_payload ->> 'description', information_img = nullif(p_payload ->> 'image', ''),
          information_publish = coalesce((p_payload ->> 'published')::boolean, false),
          user_user_id = v_user_id, information_last_update = now()
        where information_id = v_id;
        perform private.write_log('UPDATE', 'Informasi', 'ID:' || v_id, v_user_id);
      end if;

    when 'delete_information' then
      perform private.require_superuser();
      v_id := (p_payload ->> 'information_id')::bigint;
      delete from public.information where information_id = v_id;
      perform private.write_log('DELETE', 'Informasi', 'ID:' || v_id, v_user_id);

    when 'update_month' then
      perform private.require_superuser();
      v_id := (p_payload ->> 'month_id')::bigint;
      update public.month set month_name = btrim(p_payload ->> 'month_name') where month_id = v_id;
      perform private.write_log('UPDATE', 'Bulan', 'ID:' || v_id, v_user_id);

    when 'update_settings' then
      perform private.require_superuser();
      for v_item in select jsonb_build_object('key', key, 'value', value) from jsonb_each_text(p_payload) loop
        if v_item ->> 'key' in (
          'setting_school', 'setting_address', 'setting_phone', 'setting_district',
          'setting_city', 'setting_logo', 'setting_level', 'setting_user_sms',
          'setting_pass_sms', 'setting_sms'
        ) then
          if not ((v_item ->> 'key') = 'setting_pass_sms' and (v_item ->> 'value') = '********') then
            insert into public.setting (setting_name, setting_value, setting_last_update)
            values (v_item ->> 'key', v_item ->> 'value', now())
            on conflict (setting_name) do update set setting_value = excluded.setting_value, setting_last_update = now();
          end if;
        end if;
      end loop;
      perform private.write_log('UPDATE', 'Pengaturan Sekolah', 'Pengaturan diperbarui', v_user_id);

    when 'save_holiday' then
      perform private.require_superuser();
      v_id := nullif(p_payload ->> 'id', '')::bigint;
      if v_id is null then
        insert into public.holiday (year, date, info)
        values (extract(year from (p_payload ->> 'date')::date), (p_payload ->> 'date')::date, btrim(p_payload ->> 'info'))
        returning id into v_id;
        perform private.write_log('CREATE', 'Hari Libur', 'ID:' || v_id, v_user_id);
      else
        update public.holiday set year = extract(year from (p_payload ->> 'date')::date),
          date = (p_payload ->> 'date')::date, info = btrim(p_payload ->> 'info') where id = v_id;
        perform private.write_log('UPDATE', 'Hari Libur', 'ID:' || v_id, v_user_id);
      end if;

    when 'delete_holiday' then
      perform private.require_superuser();
      v_id := (p_payload ->> 'id')::bigint;
      delete from public.holiday where id = v_id;
      perform private.write_log('DELETE', 'Hari Libur', 'ID:' || v_id, v_user_id);

    when 'import_holidays' then
      perform private.require_superuser();
      for v_item in select value from jsonb_array_elements(p_payload -> 'items') loop
        insert into public.holiday (year, date, info)
        select extract(year from (v_item ->> 'date')::date), (v_item ->> 'date')::date, btrim(v_item ->> 'info')
        where not exists (select 1 from public.holiday where date = (v_item ->> 'date')::date);
      end loop;
      perform private.write_log('CREATE', 'Hari Libur', 'Import hari libur', v_user_id);

    when 'update_profile' then
      update public.users set user_full_name = btrim(p_payload ->> 'full_name'),
        user_description = nullif(btrim(p_payload ->> 'description'), ''),
        user_image = nullif(p_payload ->> 'image', ''), user_last_update = now()
      where user_id = v_user_id;
      perform private.write_log('UPDATE', 'Profil Admin', 'Profil sendiri diperbarui', v_user_id);

    else
      raise exception 'Aksi tidak dikenal: %', p_action using errcode = '22023';
  end case;

  return jsonb_build_object('ok', true, 'id', v_id, 'receipt_number', v_receipt);
end
$$;

revoke all on function public.admin_get_resource(text, jsonb) from public;
revoke all on function public.admin_mutate(text, jsonb) from public;
grant execute on function public.admin_get_resource(text, jsonb) to authenticated;
grant execute on function public.admin_mutate(text, jsonb) to authenticated;

commit;
