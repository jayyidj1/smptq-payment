update public.information
set
  information_title = btrim(
    regexp_replace(information_title, '[[:space:]]*pesantren[[:space:]]*', ' ', 'gi')
  ),
  information_desc = btrim(
    regexp_replace(
      regexp_replace(information_desc, '[[:space:]]*pesantren[[:space:]]*', ' ', 'gi'),
      '[[:space:]]+([.,!?;:])',
      '\1',
      'g'
    )
  ),
  information_last_update = now()
where information_title ~* 'pesantren'
   or information_desc ~* 'pesantren';
