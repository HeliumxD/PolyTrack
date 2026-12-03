-- In Supabase: SQL Editor -> New query -> alles einfügen -> Run
-- Das Skript kann auch ausgeführt werden, wenn du die alte Version schon eingerichtet hast.

create table if not exists maps (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 60),
  sort serial
);
-- Register (official / community / custom), Oberkategorie und Ersteller
alter table maps add column if not exists category text not null default 'custom'
  check (category in ('official', 'community', 'custom'));
alter table maps add column if not exists grp text check (grp is null or char_length(grp) between 1 and 60);
alter table maps add column if not exists created_by uuid references auth.users(id) on delete set null;
-- Bestehende Maps einsortieren (nur beim ersten Mal, danach ist grp gesetzt)
update maps set category = 'official', grp = initcap(split_part(name, ' ', 1))
  where grp is null and lower(name) ~ '^(summer|winter|desert) [0-9]+$';
update maps set grp = 'Unbekannt' where grp is null;
-- Gleicher Map-Name ist erlaubt, solange er in einer anderen Oberkategorie liegt
drop index if exists maps_name_unique;
create unique index if not exists maps_name_unique2 on maps (category, lower(coalesce(grp, '')), lower(name));

-- Neue Maps von der Webseite sind immer "custom" und landen in der Oberkategorie ihres Erstellers.
-- (Im SQL Editor eingefügte Maps, z. B. Community-Tracks, bleiben wie angegeben.)
create or replace function set_map_owner() returns trigger
language plpgsql set search_path = public as $$
begin
  if auth.uid() is not null then
    new.category := 'custom';
    new.created_by := auth.uid();
    new.grp := coalesce(nullif(left(split_part(coalesce(auth.jwt() ->> 'email', ''), '@', 1), 60), ''), 'unbekannt');
  end if;
  return new;
end $$;
drop trigger if exists map_owner on maps;
create trigger map_owner before insert on maps
  for each row execute function set_map_owner();

create table if not exists scores (
  id uuid primary key default gen_random_uuid(),
  map_id uuid not null references maps(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 30),
  ms integer not null check (ms > 0 and ms <= 86400000),
  created_at timestamptz not null default now()
);
alter table scores add column if not exists user_id uuid references auth.users(id) on delete set null;
create index if not exists scores_map_idx on scores (map_id, ms);
create index if not exists scores_user_idx on scores (user_id);

-- Name und Besitzer kommen immer vom eingeloggten Konto (nicht vom Browser)
create or replace function set_score_owner() returns trigger
language plpgsql set search_path = public as $$
begin
  new.user_id := auth.uid();
  -- auf 30 Zeichen kürzen (sonst schlägt der Check fehl), leerer Name -> 'unbekannt'
  new.name := coalesce(nullif(left(split_part(coalesce(auth.jwt() ->> 'email', ''), '@', 1), 30), ''), 'unbekannt');
  new.created_at := now();
  return new;
end $$;
drop trigger if exists score_owner on scores;
create trigger score_owner before insert on scores
  for each row execute function set_score_owner();

alter table maps enable row level security;
alter table scores enable row level security;

-- alte, offene Regeln entfernen
drop policy if exists "maps lesen" on maps;
drop policy if exists "maps anlegen" on maps;
drop policy if exists "scores lesen" on scores;
drop policy if exists "scores eintragen" on scores;
drop policy if exists "scores loeschen" on scores;
drop policy if exists "maps_select" on maps;
drop policy if exists "maps_insert" on maps;
drop policy if exists "scores_select" on scores;
drop policy if exists "scores_insert" on scores;
drop policy if exists "scores_delete" on scores;
drop policy if exists "maps_delete" on maps;

-- Lesen darf jeder, Schreiben nur eingeloggt, Löschen nur eigene Zeiten bzw. eigene Custom-Maps
create policy "maps_select" on maps for select using (true);
create policy "maps_insert" on maps for insert to authenticated with check (category = 'custom' and created_by = auth.uid());
create policy "maps_delete" on maps for delete to authenticated using (category = 'custom' and created_by = auth.uid());
create policy "scores_select" on scores for select using (true);
create policy "scores_insert" on scores for insert to authenticated with check (user_id = auth.uid());
create policy "scores_delete" on scores for delete to authenticated using (user_id = auth.uid());

-- ---------- Official Tracks ----------
insert into maps (name, category, grp) values
  ('Summer 1', 'official', 'Summer'), ('Summer 2', 'official', 'Summer'), ('Summer 3', 'official', 'Summer'), ('Summer 4', 'official', 'Summer'),
  ('Summer 5', 'official', 'Summer'), ('Summer 6', 'official', 'Summer'), ('Summer 7', 'official', 'Summer'),
  ('Winter 1', 'official', 'Winter'), ('Winter 2', 'official', 'Winter'), ('Winter 3', 'official', 'Winter'),
  ('Winter 4', 'official', 'Winter'), ('Winter 5', 'official', 'Winter'),
  ('Desert 1', 'official', 'Desert'), ('Desert 2', 'official', 'Desert'), ('Desert 3', 'official', 'Desert'),
  ('Desert 4', 'official', 'Desert'), ('Desert 5', 'official', 'Desert')
on conflict do nothing;

-- ---------- Community Tracks ----------
insert into maps (name, category, grp) values
  ('La Infinite', 'community', '0.6.3'), ('Oyasumi', 'community', '0.6.3'), ('Zenith', 'community', '0.6.3'), ('Wintertide', 'community', '0.6.3'),
  ('The CrossFades', 'community', '0.6.3'), ('Out of Bounds', 'community', '0.6.3'), ('Solaris', 'community', '0.6.3'),
  ('Evanescent Bliss', 'community', '0.6.3'), ('Atlantis', 'community', '0.6.3'), ('Tucks Factory', 'community', '0.6.3'),
  ('Apostle', 'community', '0.6.1'), ('Stardust', 'community', '0.6.1'), ('Overclocked', 'community', '0.6.1'), ('Amberbound', 'community', '0.6.1'),
  ('The Eldritch Estate', 'community', '0.6.1'), ('Star Bound', 'community', '0.6.1'), ('Natsu', 'community', '0.6.1'),
  ('Lenore', 'community', '0.6.1'), ('sandy lanes II', 'community', '0.6.1'), ('Planet 97', 'community', '0.6.1'),
  ('Marvelous Marble', 'community', '0.6.0'), ('Arx Lucida', 'community', '0.6.0'), ('Koselig', 'community', '0.6.0'), ('Sky Bound', 'community', '0.6.0'),
  ('ShardMir', 'community', '0.6.0'), ('Steinwallburg', 'community', '0.6.0'), ('Paradise Palace', 'community', '0.6.0'),
  ('Sunken Glyphs', 'community', '0.6.0'), ('Grimspyre', 'community', '0.6.0'), ('Magenta Mines', 'community', '0.6.0'),
  ('Cruising Altitude', 'community', '0.6.0'), ('Termite Terror', 'community', '0.6.0'), ('4 seasons', 'community', '0.6.0'), ('Lost at sea', 'community', '0.6.0'),
  ('Frosted Fjords', 'community', '0.6.0'), ('Levitation', 'community', '0.6.0'), ('Frozen Ramparts', 'community', '0.6.0'), ('Tanlged Cliffs', 'community', '0.6.0'),
  ('Sludge Pipe Circuit', 'community', '0.6.0'),
  ('Zealot', 'community', '0.5.2'), ('Shrouded Oasis', 'community', '0.5.2'), ('Cogware', 'community', '0.5.2'), ('Land of the Rising Sun', 'community', '0.5.2'),
  ('Midas Metropolis', 'community', '0.5.2'), ('Frozen In Time', 'community', '0.5.2'), ('Winterfell', 'community', '0.5.2'), ('Launch Control', 'community', '0.5.2'),
  ('Fractured Shores', 'community', '0.5.2'), ('Starry Tropisx', 'community', '0.5.2'),
  ('Flying Dreams', 'community', '0.5.1'), ('Ghost City', 'community', '0.5.1'), ('Mos Espa', 'community', '0.5.1'), ('Joenail Jones', 'community', '0.5.1'),
  ('Anubis', 'community', '0.5.1'), ('Natsujo', 'community', '0.5.1'),
  ('Arabica', 'community', '0.5.0'), ('Hyperions Sanctuary', 'community', '0.5.0'), ('Winter Hollow', 'community', '0.5.0'), ('Clay temples', 'community', '0.5.0'),
  ('Las Calles', 'community', '0.5.0'), ('Desert Stallion', 'community', '0.5.0'), ('Last Remnant', 'community', '0.5.0'), ('lu muvimento', 'community', '0.5.0'),
  ('90xReset', 'community', '0.5.0'), ('Opal Palace - Repolished', 'community', '0.5.0'), ('Re : Akina', 'community', '0.5.0'), ('Sandline Ultimatum', 'community', '0.5.0'),
  ('Malformations', 'community', '0.5.0'), ('Snow Park', 'community', '0.5.0'), ('concrete jungle', 'community', '0.5.0')
on conflict do nothing;

-- ---------- Freigaben für die Webseite (neuere Supabase-Projekte machen das nicht mehr automatisch) ----------
grant usage on schema public to anon, authenticated;
grant select on maps, scores to anon, authenticated;
grant insert on maps, scores to authenticated;
grant delete on scores, maps to authenticated;
grant usage, select on all sequences in schema public to authenticated;

-- ---------- Chat ----------
create table if not exists messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete set null,
  name text not null check (char_length(name) between 1 and 30),
  text text not null check (char_length(btrim(text)) between 1 and 5000),
  created_at timestamptz not null default now()
);
create index if not exists messages_created_idx on messages (created_at);

-- Absender, Name und Zeit kommen immer vom Server (nicht vom Browser)
create or replace function set_message_owner() returns trigger
language plpgsql set search_path = public as $$
begin
  new.user_id := auth.uid();
  new.name := coalesce(nullif(left(split_part(coalesce(auth.jwt() ->> 'email', ''), '@', 1), 30), ''), 'unbekannt');
  new.text := btrim(new.text);
  new.created_at := now();
  return new;
end $$;
drop trigger if exists message_owner on messages;
create trigger message_owner before insert on messages
  for each row execute function set_message_owner();

alter table messages enable row level security;
drop policy if exists "messages_select" on messages;
drop policy if exists "messages_insert" on messages;
drop policy if exists "messages_delete" on messages;
-- Chat lesen und schreiben nur eingeloggt, löschen nur eigene Nachrichten
create policy "messages_select" on messages for select to authenticated using (true);
create policy "messages_insert" on messages for insert to authenticated with check (user_id = auth.uid());
create policy "messages_delete" on messages for delete to authenticated using (user_id = auth.uid());

grant select, insert, delete on messages to authenticated;

-- ---------- Weltrekord pro Map (manuell eingetragen) ----------
alter table maps add column if not exists wr_ms integer check (wr_ms is null or (wr_ms > 0 and wr_ms <= 86400000));
alter table maps add column if not exists wr_name text check (wr_name is null or char_length(wr_name) <= 40);
-- Eingeloggte dürfen bei Maps nur den Weltrekord ändern (nicht den Namen o. Ä.)
drop policy if exists "maps_update_wr" on maps;
create policy "maps_update_wr" on maps for update to authenticated using (true) with check (true);
grant update (wr_ms, wr_name) on maps to authenticated;

-- ---------- Track-Codes (zum Kopieren in PolyTrack) ----------
create table if not exists track_codes (
  map_id uuid primary key references maps(id) on delete cascade,
  code text not null check (char_length(code) between 1 and 10000),
  name text,
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);

-- Wer den Code eingetragen hat und wann, setzt der Server; Leerzeichen/Zeilenumbrüche werden entfernt
create or replace function set_code_owner() returns trigger
language plpgsql set search_path = public as $$
begin
  new.updated_by := auth.uid();
  new.name := coalesce(nullif(left(split_part(coalesce(auth.jwt() ->> 'email', ''), '@', 1), 30), ''), 'unbekannt');
  new.code := regexp_replace(new.code, '\s', '', 'g');
  new.updated_at := now();
  return new;
end $$;
drop trigger if exists code_owner on track_codes;
create trigger code_owner before insert or update on track_codes
  for each row execute function set_code_owner();

alter table track_codes enable row level security;
drop policy if exists "codes_select" on track_codes;
drop policy if exists "codes_insert" on track_codes;
drop policy if exists "codes_update" on track_codes;
drop policy if exists "codes_delete" on track_codes;
-- Lesen/Kopieren darf jeder. Ändern: bei Official/Community alle Eingeloggten, bei Custom nur wer die Map erstellt hat
create policy "codes_select" on track_codes for select using (true);
create policy "codes_insert" on track_codes for insert to authenticated
  with check (exists (select 1 from maps m where m.id = map_id and (m.category <> 'custom' or m.created_by = auth.uid())));
create policy "codes_update" on track_codes for update to authenticated
  using (exists (select 1 from maps m where m.id = map_id and (m.category <> 'custom' or m.created_by = auth.uid())))
  with check (exists (select 1 from maps m where m.id = map_id and (m.category <> 'custom' or m.created_by = auth.uid())));
create policy "codes_delete" on track_codes for delete to authenticated
  using (exists (select 1 from maps m where m.id = map_id and (m.category <> 'custom' or m.created_by = auth.uid())));

grant select on track_codes to anon, authenticated;
grant insert, update, delete on track_codes to authenticated;
