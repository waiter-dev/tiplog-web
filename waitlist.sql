-- TipLog · Launch-Liste (tiplog.at/preorder)
-- Einmal im Supabase-SQL-Editor ausführen (Projekt qqninfkcgtbxbvjanage).
-- Danach kann die Website mit dem Publishable Key Einträge anlegen — aber nur anlegen:
-- kein Lesen, kein Ändern, kein Löschen von außen. Die Liste siehst nur du im Dashboard.

create table if not exists public.waitlist (
  id          uuid primary key default gen_random_uuid(),
  email       text not null,
  source      text not null default 'launch',          -- 'launch' = nur Bescheid geben · 'founding' = Founding-Platz vorgemerkt
  page        text,                                     -- woher: 'preorder', 'home', …
  lang        text,                                     -- Browser-Sprache, z. B. 'de-AT'
  created_at  timestamptz not null default now(),
  notified_at timestamptz,                              -- wann die Launch-/Founding-Mail raus ist (manuell oder per Skript)
  constraint waitlist_email_format check (email ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]{2,}$' and length(email) <= 254),
  constraint waitlist_source_check check (source in ('launch','founding'))
);

-- E-Mail normalisieren (klein, ohne Leerzeichen)
create or replace function public.waitlist_normalize()
returns trigger language plpgsql as $$
begin
  new.email := lower(trim(new.email));
  return new;
end $$;

drop trigger if exists waitlist_normalize on public.waitlist;
create trigger waitlist_normalize
  before insert on public.waitlist
  for each row execute function public.waitlist_normalize();

-- Eine Zeile pro E-Mail und Quelle (doppelte Anmeldung → 409, die Seite zeigt trotzdem „fertig")
create unique index if not exists waitlist_email_source_key on public.waitlist (email, source);
create index if not exists waitlist_created_idx on public.waitlist (created_at);

-- RLS: anon darf nur einfügen. Kein select → die Website kann die Liste nie lesen.
alter table public.waitlist enable row level security;
drop policy if exists "anon can join waitlist" on public.waitlist;
create policy "anon can join waitlist"
  on public.waitlist for insert
  to anon
  with check (true);

-- Rechte auf das Nötigste reduzieren (Supabase vergibt sonst alles an anon/authenticated)
revoke all on public.waitlist from anon, authenticated;
grant insert (email, source, page, lang) on public.waitlist to anon;

-- Kontrolle: so siehst du die Liste (Dashboard → SQL oder Table Editor)
-- select email, source, page, created_at from public.waitlist order by created_at;
-- Founding-Reihenfolge: select email, created_at from public.waitlist where source = 'founding' order by created_at limit 100;
