begin;

-- One transactional RPC replaces many sequential mobile requests. It keeps
-- the same role checks and dependency protections as admin_mutate.
create or replace function public.admin_bulk_delete(
  p_resource text,
  p_payload jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, private, pg_temp
as $$
declare
  v_user_id bigint;
  v_ids bigint[] := '{}'::bigint[];
  v_deleted integer := 0;
  v_row_count integer := 0;
  v_item jsonb;
  v_student_id bigint;
  v_payment_id bigint;
  v_payment_type text;
  v_payment_row record;
begin
  v_user_id := private.require_staff();

  if p_resource <> 'tariffs' then
    if jsonb_typeof(coalesce(p_payload -> 'ids', '[]'::jsonb)) <> 'array' then
      raise exception 'Daftar ID tidak valid';
    end if;
    select coalesce(array_agg(distinct value::bigint), '{}'::bigint[])
      into v_ids
    from jsonb_array_elements_text(coalesce(p_payload -> 'ids', '[]'::jsonb)) as values_list(value)
    where value ~ '^[0-9]+$' and value::numeric > 0;

    if cardinality(v_ids) = 0 then
      raise exception 'Pilih minimal satu data';
    end if;
    if cardinality(v_ids) > 200 then
      raise exception 'Maksimal 200 data per operasi';
    end if;
  end if;

  case p_resource
    when 'periods' then
      perform private.require_superuser();
      if exists (select 1 from public.payment where period_period_id = any(v_ids)) then
        raise exception 'Salah satu tahun pelajaran sudah dipakai jenis pembayaran';
      end if;
      delete from public.period where period_id = any(v_ids);
      get diagnostics v_deleted = row_count;

    when 'classes' then
      perform private.require_superuser();
      if exists (select 1 from public.student where class_class_id = any(v_ids)) then
        raise exception 'Salah satu kelas masih dipakai siswa';
      end if;
      delete from public.class where class_id = any(v_ids);
      get diagnostics v_deleted = row_count;

    when 'majors' then
      perform private.require_superuser();
      if exists (select 1 from public.student where majors_majors_id = any(v_ids)) then
        raise exception 'Salah satu program keahlian masih dipakai siswa';
      end if;
      delete from public.majors where majors_id = any(v_ids);
      get diagnostics v_deleted = row_count;

    when 'positions' then
      perform private.require_superuser();
      if exists (select 1 from public.payment where pos_pos_id = any(v_ids)) then
        raise exception 'Salah satu POS sudah dipakai jenis pembayaran';
      end if;
      delete from public.pos where pos_id = any(v_ids);
      get diagnostics v_deleted = row_count;

    when 'payments' then
      perform private.require_superuser();
      if exists (select 1 from public.bulan where payment_payment_id = any(v_ids))
        or exists (select 1 from public.bebas where payment_payment_id = any(v_ids)) then
        raise exception 'Salah satu jenis pembayaran sudah memiliki assignment';
      end if;
      delete from public.payment where payment_id = any(v_ids);
      get diagnostics v_deleted = row_count;

    when 'expenses' then
      delete from public.kredit where kredit_id = any(v_ids);
      get diagnostics v_deleted = row_count;

    when 'income' then
      delete from public.debit where debit_id = any(v_ids);
      get diagnostics v_deleted = row_count;

    when 'information' then
      perform private.require_superuser();
      delete from public.information where information_id = any(v_ids);
      get diagnostics v_deleted = row_count;

    when 'holidays' then
      perform private.require_superuser();
      delete from public.holiday where id = any(v_ids);
      get diagnostics v_deleted = row_count;

    when 'free_payments' then
      for v_payment_row in
        select bebas_pay_id, bebas_bebas_id, bebas_pay_bill
        from public.bebas_pay
        where bebas_pay_id = any(v_ids)
        for update
      loop
        delete from public.log_trx
        where bebas_pay_bebas_pay_id = v_payment_row.bebas_pay_id;
        delete from public.bebas_pay
        where bebas_pay_id = v_payment_row.bebas_pay_id;
        update public.bebas
        set bebas_total_pay = greatest(
              bebas_total_pay - v_payment_row.bebas_pay_bill,
              0
            ),
            bebas_last_update = now()
        where bebas_id = v_payment_row.bebas_bebas_id;
        v_deleted := v_deleted + 1;
      end loop;

    when 'tariffs' then
      perform private.require_superuser();
      if jsonb_typeof(coalesce(p_payload -> 'items', '[]'::jsonb)) <> 'array'
        or jsonb_array_length(coalesce(p_payload -> 'items', '[]'::jsonb)) = 0 then
        raise exception 'Pilih minimal satu assignment tarif';
      end if;
      if jsonb_array_length(p_payload -> 'items') > 200 then
        raise exception 'Maksimal 200 data per operasi';
      end if;
      for v_item in select value from jsonb_array_elements(p_payload -> 'items') loop
        v_student_id := nullif(v_item ->> 'student_id', '')::bigint;
        v_payment_id := nullif(v_item ->> 'payment_id', '')::bigint;
        select payment_type into v_payment_type
        from public.payment where payment_id = v_payment_id;
        if v_payment_type = 'BULAN' then
          if exists (
            select 1 from public.bulan
            where student_student_id = v_student_id
              and payment_payment_id = v_payment_id and bulan_status
          ) then
            raise exception 'Salah satu assignment memiliki transaksi dan tidak dapat dihapus';
          end if;
          delete from public.bulan
          where student_student_id = v_student_id
            and payment_payment_id = v_payment_id;
        elsif v_payment_type = 'BEBAS' then
          if exists (
            select 1 from public.bebas
            where student_student_id = v_student_id
              and payment_payment_id = v_payment_id and bebas_total_pay > 0
          ) then
            raise exception 'Salah satu assignment memiliki cicilan dan tidak dapat dihapus';
          end if;
          delete from public.bebas
          where student_student_id = v_student_id
            and payment_payment_id = v_payment_id;
        else
          raise exception 'Jenis pembayaran tidak ditemukan';
        end if;
        get diagnostics v_row_count = row_count;
        if v_row_count > 0 then v_deleted := v_deleted + 1; end if;
      end loop;

    else
      raise exception 'Resource hapus massal tidak dikenal';
  end case;

  perform private.write_log(
    'DELETE',
    'Hapus Massal',
    p_resource || ': ' || v_deleted || ' data',
    v_user_id
  );
  return jsonb_build_object('ok', true, 'deleted', v_deleted);
end
$$;

revoke all on function public.admin_bulk_delete(text, jsonb) from public;
grant execute on function public.admin_bulk_delete(text, jsonb) to authenticated;

commit;
