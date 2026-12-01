import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function studentEmail(nis: string) {
  const domain = Deno.env.get("STUDENT_EMAIL_DOMAIN") ??
    "student.yps-miftahul-falah-diski.id";
  const normalized = nis.trim().replace(/[^a-zA-Z0-9._-]/g, "");
  return `${normalized}@${domain}`;
}

function studentValues(input: Record<string, unknown>) {
  const nullable = (value: unknown) => {
    if (value === null || value === undefined || value === "") return null;
    return value;
  };
  const status = input.status;
  return {
    student_nis: String(input.nis ?? "").trim(),
    student_nisn: nullable(input.nisn),
    student_full_name: String(input.full_name ?? "").trim(),
    student_gender: nullable(input.gender),
    student_born_place: nullable(input.born_place),
    student_born_date: nullable(input.born_date),
    student_phone: nullable(input.phone),
    student_hobby: nullable(input.hobby),
    student_address: nullable(input.address),
    student_name_of_mother: nullable(input.mother_name),
    student_name_of_father: nullable(input.father_name),
    student_parent_phone: nullable(input.parent_phone),
    class_class_id: nullable(input.class_id),
    majors_majors_id: nullable(input.majors_id),
    student_status: status === true || status === 1 || status === "1",
    student_last_update: new Date().toISOString(),
  };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") return json({ message: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRole = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const authorization = req.headers.get("Authorization");
  if (!supabaseUrl || !serviceRole) {
    return json({ message: "Konfigurasi server tidak lengkap." }, 500);
  }
  if (!authorization?.startsWith("Bearer ")) {
    return json({ message: "Sesi login diperlukan." }, 401);
  }

  const admin = createClient(supabaseUrl, serviceRole, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  try {
    const token = authorization.slice("Bearer ".length);
    const { data: authData, error: authError } = await admin.auth.getUser(token);
    if (authError || !authData.user) {
      return json({ message: "Sesi login tidak valid." }, 401);
    }

    const { data: profile, error: profileError } = await admin
      .from("users")
      .select("user_id,user_roles!inner(role_name)")
      .eq("auth_user_id", authData.user.id)
      .eq("user_is_deleted", false)
      .maybeSingle();
    if (profileError || !profile) {
      return json({ message: "Profil admin tidak ditemukan." }, 403);
    }
    const relation = profile.user_roles as
      | { role_name?: string }
      | Array<{ role_name?: string }>;
    const role = Array.isArray(relation)
      ? relation[0]?.role_name
      : relation?.role_name;
    const isStaff = role === "SUPERUSER" || role === "USER";
    const isSuperuser = role === "SUPERUSER";
    if (!isStaff) return json({ message: "Akses ditolak." }, 403);

    const body = await req.json() as Record<string, unknown>;
    const action = String(body.action ?? "");
    const studentId = Number(body.student_id ?? 0);

    if (action === "create") {
      if (!isSuperuser) return json({ message: "Akses ditolak." }, 403);
      const input = (body.student ?? {}) as Record<string, unknown>;
      const values = studentValues(input);
      const password = String(input.password ?? "");
      if (!values.student_nis || !values.student_full_name) {
        return json({ message: "NIS dan nama lengkap wajib diisi." }, 422);
      }
      if (password.length < 6) {
        return json({ message: "Password minimal 6 karakter." }, 422);
      }

      const { data: created, error: createError } =
        await admin.auth.admin.createUser({
          email: studentEmail(values.student_nis),
          password,
          email_confirm: true,
          user_metadata: { account_type: "student", nis: values.student_nis },
        });
      if (createError || !created.user) {
        return json({ message: createError?.message ?? "Akun siswa gagal dibuat." }, 400);
      }

      const { data: inserted, error: insertError } = await admin
        .from("student")
        .insert({
          ...values,
          auth_user_id: created.user.id,
          student_input_date: new Date().toISOString(),
        })
        .select("student_id")
        .single();
      if (insertError || !inserted) {
        await admin.auth.admin.deleteUser(created.user.id);
        return json({ message: insertError?.message ?? "Data siswa gagal dibuat." }, 400);
      }
      const { data } = await admin.rpc("get_student_detail_internal", {
        p_student_id: inserted.student_id,
      });
      return json({ data }, 201);
    }

    if (action === "update") {
      if (!isSuperuser) return json({ message: "Akses ditolak." }, 403);
      const input = (body.student ?? {}) as Record<string, unknown>;
      const values = studentValues(input);
      const { data: existing, error: existingError } = await admin
        .from("student")
        .select("auth_user_id,student_nis")
        .eq("student_id", studentId)
        .maybeSingle();
      if (existingError || !existing) {
        return json({ message: "Siswa tidak ditemukan." }, 404);
      }
      if (existing.auth_user_id && existing.student_nis !== values.student_nis) {
        const { error } = await admin.auth.admin.updateUserById(
          existing.auth_user_id,
          {
            email: studentEmail(values.student_nis),
            user_metadata: { account_type: "student", nis: values.student_nis },
          },
        );
        if (error) return json({ message: error.message }, 400);
      }
      const { error } = await admin
        .from("student")
        .update(values)
        .eq("student_id", studentId);
      if (error) return json({ message: error.message }, 400);
      const { data } = await admin.rpc("get_student_detail_internal", {
        p_student_id: studentId,
      });
      return json({ data });
    }

    if (action === "reset_password") {
      const password = String(body.password ?? "");
      if (password.length < 6) {
        return json({ message: "Password minimal 6 karakter." }, 422);
      }
      const { data: student, error } = await admin
        .from("student")
        .select("auth_user_id,student_nis")
        .eq("student_id", studentId)
        .maybeSingle();
      if (error || !student) return json({ message: "Siswa tidak ditemukan." }, 404);

      if (student.auth_user_id) {
        const { error: updateError } = await admin.auth.admin.updateUserById(
          student.auth_user_id,
          { password },
        );
        if (updateError) return json({ message: updateError.message }, 400);
      } else {
        const { data: created, error: createError } =
          await admin.auth.admin.createUser({
            email: studentEmail(student.student_nis),
            password,
            email_confirm: true,
            user_metadata: { account_type: "student", nis: student.student_nis },
          });
        if (createError || !created.user) {
          return json({ message: createError?.message ?? "Akun siswa gagal dibuat." }, 400);
        }
        const { error: linkError } = await admin
          .from("student")
          .update({ auth_user_id: created.user.id, student_last_update: new Date().toISOString() })
          .eq("student_id", studentId);
        if (linkError) {
          await admin.auth.admin.deleteUser(created.user.id);
          return json({ message: linkError.message }, 400);
        }
      }
      return json({ data: true });
    }

    if (action === "bulk_delete") {
      if (!isSuperuser) return json({ message: "Akses ditolak." }, 403);
      const rawIds = Array.isArray(body.student_ids) ? body.student_ids : [];
      const studentIds = [...new Set(
        rawIds
          .map((value) => Number(value))
          .filter((value) => Number.isSafeInteger(value) && value > 0),
      )];
      if (studentIds.length === 0) {
        return json({ message: "Pilih minimal satu siswa." }, 422);
      }
      if (studentIds.length > 200) {
        return json({ message: "Maksimal 200 siswa per operasi." }, 422);
      }

      const { data: students, error } = await admin
        .from("student")
        .select("student_id,auth_user_id")
        .in("student_id", studentIds);
      if (error) return json({ message: error.message }, 400);
      if (!students?.length) {
        return json({ message: "Siswa tidak ditemukan." }, 404);
      }

      const foundIds = students.map((student) => student.student_id);
      const { error: deleteError } = await admin
        .from("student")
        .delete()
        .in("student_id", foundIds);
      if (deleteError) return json({ message: deleteError.message }, 400);

      let authCleanupFailed = 0;
      for (const student of students) {
        if (!student.auth_user_id) continue;
        const { error: authDeleteError } = await admin.auth.admin.deleteUser(
          student.auth_user_id,
        );
        if (authDeleteError) authCleanupFailed++;
      }
      return json({
        data: {
          deleted: foundIds.length,
          auth_cleanup_failed: authCleanupFailed,
        },
      });
    }

    if (action === "delete") {
      if (!isSuperuser) return json({ message: "Akses ditolak." }, 403);
      const { data: student, error } = await admin
        .from("student")
        .select("auth_user_id")
        .eq("student_id", studentId)
        .maybeSingle();
      if (error || !student) return json({ message: "Siswa tidak ditemukan." }, 404);
      const { error: deleteError } = await admin
        .from("student")
        .delete()
        .eq("student_id", studentId);
      if (deleteError) return json({ message: deleteError.message }, 400);
      if (student.auth_user_id) {
        await admin.auth.admin.deleteUser(student.auth_user_id);
      }
      return json({ data: true });
    }

    return json({ message: "Aksi tidak dikenal." }, 422);
  } catch (error) {
    return json(
      { message: error instanceof Error ? error.message : "Permintaan gagal." },
      500,
    );
  }
});
