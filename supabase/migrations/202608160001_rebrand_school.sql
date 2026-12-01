-- Keep the live Supabase branding aligned with the Flutter application.
insert into public.setting (setting_name, setting_value, setting_last_update)
values
  ('setting_school', 'YPS MIFTAHUL FALAH DISKI', now()),
  ('setting_logo', 'asset/images/icon/logo.png', now())
on conflict (setting_name) do update
set setting_value = excluded.setting_value,
    setting_last_update = excluded.setting_last_update;
