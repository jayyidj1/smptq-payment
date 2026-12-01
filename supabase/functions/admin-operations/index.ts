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
  return `${nis.trim().replace(/[^a-zA-Z0-9._-]/g, "")}@${domain}`;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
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

    const { data: caller, error: callerError } = await admin
      .from("users")
      .select("user_id,user_roles!inner(role_name)")
      .eq("auth_user_id", authData.user.id)
      .eq("user_is_deleted", false)
      .maybeSingle();
    if (callerError || !caller) {
      return json({ message: "Profil admin tidak ditemukan." }, 403);
    }
    const relation = caller.user_roles as
      | { role_name?: string }
      | Array<{ role_name?: string }>;
    const role = Array.isArray(relation)
      ? relation[0]?.role_name
      : relation?.role_name;
    if (role !== "SUPERUSER") {
      return json({ message: "Akses SUPERUSER diperlukan." }, 403);
    }

    const body = await req.json() as Record<string, unknown>;
    const action = String(body.action ?? "");

    if (action === "create_user") {
      const email = String(body.email ?? "").trim().toLowerCase();
      const fullName = String(body.full_name ?? "").trim();
      const password = String(body.password ?? "");
      const requestedRole = String(body.role ?? "USER").toUpperCase();
      if (!email.includes("@") || !fullName) {
        return json({ message: "Email dan nama lengkap wajib diisi." }, 422);
      }
      if (password.length < 6) {
        return json({ message: "Password minimal 6 karakter." }, 422);
      }
      if (!["SUPERUSER", "USER"].includes(requestedRole)) {
        return json({ message: "Role tidak valid." }, 422);
      }

      const { data: roleRow, error: roleError } = await admin
        .from("user_roles")
        .select("role_id")
        .eq("role_name", requestedRole)
        .single();
      if (roleError) return json({ message: roleError.message }, 400);

      const { data: created, error: createError } =
        await admin.auth.admin.createUser({
          email,
          password,
          email_confirm: true,
          user_metadata: { account_type: "admin" },
        });
      if (createError || !created.user) {
        return json({ message: createError?.message ?? "Akun gagal dibuat." }, 400);
      }

      const { data: inserted, error: insertError } = await admin
        .from("users")
        .insert({
          auth_user_id: created.user.id,
          user_email: email,
          user_full_name: fullName,
          user_description: String(body.description ?? "") || null,
          user_image: String(body.image ?? "") || null,
          user_role_role_id: roleRow.role_id,
          user_is_deleted: false,
        })
        .select("user_id")
        .single();
      if (insertError || !inserted) {
        await admin.auth.admin.deleteUser(created.user.id);
        return json({ message: insertError?.message ?? "Profil gagal dibuat." }, 400);
      }
      await admin.from("logs").insert({
        log_action: "CREATE",
        log_module: "Manajemen Pengguna",
        log_info: `ID:${inserted.user_id};Email:${email}`,
        user_id: caller.user_id,
      });
      return json({ data: { user_id: inserted.user_id } }, 201);
    }

    if (action === "update_user") {
      const userId = Number(body.user_id ?? 0);
      const requestedRole = String(body.role ?? "USER").toUpperCase();
      const { data: roleRow, error: roleError } = await admin
        .from("user_roles")
        .select("role_id")
        .eq("role_name", requestedRole)
        .single();
      if (roleError) return json({ message: roleError.message }, 400);
      const { error } = await admin.from("users").update({
        user_full_name: String(body.full_name ?? "").trim(),
        user_description: String(body.description ?? "") || null,
        user_image: String(body.image ?? "") || null,
        user_role_role_id: roleRow.role_id,
        user_last_update: new Date().toISOString(),
      }).eq("user_id", userId);
      if (error) return json({ message: error.message }, 400);
      await admin.from("logs").insert({
        log_action: "UPDATE",
        log_module: "Manajemen Pengguna",
        log_info: `ID:${userId}`,
        user_id: caller.user_id,
      });
      return json({ data: true });
    }

    if (action === "reset_user_password") {
      const userId = Number(body.user_id ?? 0);
      const password = String(body.password ?? "");
      if (password.length < 6) {
        return json({ message: "Password minimal 6 karakter." }, 422);
      }
      const { data: profile, error } = await admin.from("users")
        .select("auth_user_id,user_email").eq("user_id", userId).maybeSingle();
      if (error || !profile) return json({ message: "User tidak ditemukan." }, 404);
      if (profile.auth_user_id) {
        const { error: updateError } = await admin.auth.admin.updateUserById(
          profile.auth_user_id,
          { password },
        );
        if (updateError) return json({ message: updateError.message }, 400);
      } else {
        const { data: created, error: createError } =
          await admin.auth.admin.createUser({
            email: profile.user_email,
            password,
            email_confirm: true,
            user_metadata: { account_type: "admin" },
          });
        if (createError || !created.user) {
          return json({ message: createError?.message ?? "Akun gagal dibuat." }, 400);
        }
        await admin.from("users").update({ auth_user_id: created.user.id })
          .eq("user_id", userId);
      }
      await admin.from("logs").insert({
        log_action: "RESET PASSWORD",
        log_module: "Manajemen Pengguna",
        log_info: `ID:${userId}`,
        user_id: caller.user_id,
      });
      return json({ data: true });
    }

    if (action === "toggle_user") {
      const userId = Number(body.user_id ?? 0);
      const active = body.active === true;
      if (userId === Number(caller.user_id) && !active) {
        return json({ message: "Akun sendiri tidak dapat dinonaktifkan." }, 422);
      }
      const { data: profile, error } = await admin.from("users")
        .select("auth_user_id").eq("user_id", userId).maybeSingle();
      if (error || !profile) return json({ message: "User tidak ditemukan." }, 404);
      const { error: updateError } = await admin.from("users").update({
        user_is_deleted: !active,
        user_last_update: new Date().toISOString(),
      }).eq("user_id", userId);
      if (updateError) return json({ message: updateError.message }, 400);
      if (profile.auth_user_id) {
        const { error: authUpdateError } = await admin.auth.admin.updateUserById(
          profile.auth_user_id,
          { ban_duration: active ? "none" : "876000h" },
        );
        if (authUpdateError) return json({ message: authUpdateError.message }, 400);
      }
      await admin.from("logs").insert({
        log_action: active ? "ENABLE" : "DISABLE",
        log_module: "Manajemen Pengguna",
        log_info: `ID:${userId}`,
        user_id: caller.user_id,
      });
      return json({ data: true });
    }

    if (action === "import_students") {
      const rows = Array.isArray(body.items) ? body.items as Record<string, unknown>[] : [];
      const summary = { success: 0, failed: 0, duplicate: 0, errors: [] as string[] };
      for (const input of rows) {
        const nis = String(input.nis ?? "").trim();
        const fullName = String(input.full_name ?? "").trim();
        const password = String(input.password ?? "");
        if (!nis || !fullName || password.length < 6) {
          summary.failed++;
          summary.errors.push(`${nis || "-"}: data wajib/password tidak valid`);
          continue;
        }
        const { data: existing } = await admin.from("student")
          .select("student_id").eq("student_nis", nis).maybeSingle();
        if (existing) {
          summary.duplicate++;
          continue;
        }
        const { data: created, error: createError } =
          await admin.auth.admin.createUser({
            email: studentEmail(nis), password, email_confirm: true,
            user_metadata: { account_type: "student", nis },
          });
        if (createError || !created.user) {
          summary.failed++;
          summary.errors.push(`${nis}: ${createError?.message ?? "akun gagal dibuat"}`);
          continue;
        }
        const { error: insertError } = await admin.from("student").insert({
          auth_user_id: created.user.id,
          student_nis: nis,
          student_nisn: input.nisn || null,
          student_full_name: fullName,
          student_gender: input.gender || null,
          student_born_place: input.born_place || null,
          student_born_date: input.born_date || null,
          student_hobby: input.hobby || null,
          student_phone: input.phone || null,
          student_address: input.address || null,
          student_name_of_mother: input.mother_name || null,
          student_name_of_father: input.father_name || null,
          student_parent_phone: input.parent_phone || null,
          class_class_id: input.class_id || null,
          majors_majors_id: input.majors_id || null,
          student_status: true,
        });
        if (insertError) {
          await admin.auth.admin.deleteUser(created.user.id);
          summary.failed++;
          summary.errors.push(`${nis}: ${insertError.message}`);
        } else {
          summary.success++;
        }
      }
      await admin.from("logs").insert({
        log_action: "IMPORT",
        log_module: "Siswa",
        log_info: `Sukses:${summary.success};Gagal:${summary.failed};Duplikat:${summary.duplicate}`,
        user_id: caller.user_id,
      });
      return json({ data: summary });
    }

    if (action === "backup") {
      const tables = [
        "user_roles", "users", "class", "majors", "student", "period",
        "pos", "payment", "month", "bulan", "bebas", "bebas_pay",
        "setting", "kredit", "debit", "holiday", "letter", "information",
        "logs", "log_trx",
      ];
      const snapshot: Record<string, unknown> = {
        generated_at: new Date().toISOString(),
        format: "SMPTQ_SUPABASE_JSON_V1",
      };
      for (const table of tables) {
        const { data, error } = await admin.from(table).select("*");
        if (error) return json({ message: `Backup ${table}: ${error.message}` }, 500);
        snapshot[table] = data ?? [];
      }
      await admin.from("logs").insert({
        log_action: "BACKUP",
        log_module: "Maintenance",
        log_info: "Snapshot database dibuat",
        user_id: caller.user_id,
      });
      return json({ data: snapshot });
    }

    return json({ message: "Aksi tidak dikenal." }, 422);
  } catch (error) {
    return json(
      { message: error instanceof Error ? error.message : "Permintaan gagal." },
      500,
    );
  }
});
