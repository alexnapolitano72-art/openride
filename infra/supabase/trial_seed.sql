-- ============================================================================
-- OpenRide - seed minimo per una PROVA su Supabase Cloud
--
-- Come si usa:
--   1. Dopo `supabase db push` (le tabelle esistono gia').
--   2. Apri il progetto su supabase.com -> SQL Editor -> New query.
--   3. Incolla TUTTO questo file e premi Run.
--
-- Cosa crea: operatore, configurazione dispatch, tariffe, regole compliance IT.
-- Cosa NON crea: utenti demo. L'utente admin si crea dal pannello
-- Authentication -> Users (vedi docs/TRIAL-CLOUD-IT.md, Fase 4).
--
-- Idempotente: puoi rilanciarlo senza duplicare nulla.
-- ============================================================================

begin;

-- ----------------------------------------------------------------------------
-- 1. OPERATORE  <<< MODIFICA QUI I TUOI DATI >>>
-- ----------------------------------------------------------------------------
insert into public.operators (
  id, name, legal_name, contact_email, contact_phone, support_phone,
  branding_primary_color, timezone, currency, country, state
) values (
  '00000000-0000-0000-0000-000000000001',  -- lascia questo ID: è l'operatore di default
  'OpenRide Trial',                        -- nome commerciale
  'OpenRide Trial Srl',                    -- ragione sociale
  'tua@email.it',                          -- email contatto
  '+39 000 000 0000',                      -- telefono contatto
  '+39 000 000 0000',                      -- telefono supporto
  '#1f6feb',                               -- colore primario (hex)
  'Europe/Rome',                           -- fuso orario
  'EUR',                                   -- valuta
  'IT',                                    -- paese
  null                                     -- regione/stato (facoltativo)
)
on conflict (id) do update set
  name                   = excluded.name,
  legal_name             = excluded.legal_name,
  contact_email          = excluded.contact_email,
  contact_phone          = excluded.contact_phone,
  support_phone          = excluded.support_phone,
  branding_primary_color = excluded.branding_primary_color,
  timezone               = excluded.timezone,
  currency               = excluded.currency,
  country                = excluded.country,
  state                  = excluded.state;

-- ----------------------------------------------------------------------------
-- 2. CONFIGURAZIONE APPLICATIVA (dispatch, fatigue, retention)
-- ----------------------------------------------------------------------------
insert into public.app_config (operator_id, key, value, description)
select '00000000-0000-0000-0000-000000000001', key, value, description
from (values
  ('dispatch.offer_timeout_s', '15'::jsonb, 'Secondi per rispondere a un''offerta'),
  ('dispatch.max_attempts', '5'::jsonb, 'Numero massimo di offerte consecutive'),
  ('dispatch.search_radius_m', '10000'::jsonb, 'Raggio iniziale di ricerca autisti (metri)'),
  ('fatigue.max_drive_time_s', '43200'::jsonb, 'Limite di guida continua (12h)'),
  ('fatigue.rest_after_lockout_s', '36000'::jsonb, 'Riposo obbligatorio dopo il blocco (10h)'),
  ('retention.trip_locations_days', '90'::jsonb, 'Giorni di conservazione del tracciato GPS'),
  ('retention.records_years', '7'::jsonb, 'Anni di conservazione corse/pagamenti/incidenti'),
  ('booking.scheduled_lookahead_min', '15'::jsonb, 'Anticipo promozione corse programmate (min)')
) as t(key, value, description)
on conflict (operator_id, key) do update set value = excluded.value;

-- ----------------------------------------------------------------------------
-- 3. TARIFFE (valori in centesimi di euro)
--    base_cents 350 = 3,50 EUR | per_km_cents 220 = 2,20 EUR/km
-- ----------------------------------------------------------------------------
insert into public.fare_rules (
  id, name, vehicle_type, base_cents, per_km_cents, per_min_cents,
  minimum_cents, booking_fee_cents, cancellation_fee_cents,
  night_surcharge_pct, airport_surcharge_cents, is_active, operator_id
) values
  ('11111111-1111-1111-1111-111111111101',
   'Sedan - standard', 'sedan', 350, 220, 65, 1200, 150, 800, 20, 500, true,
   '00000000-0000-0000-0000-000000000001'),
  ('11111111-1111-1111-1111-111111111102',
   'Accessibile - standard', 'wheelchair_accessible', 400, 250, 65, 1500, 0, 800, 20, 500, true,
   '00000000-0000-0000-0000-000000000001')
on conflict (id) do update set
  name                    = excluded.name,
  base_cents              = excluded.base_cents,
  per_km_cents            = excluded.per_km_cents,
  per_min_cents           = excluded.per_min_cents,
  minimum_cents           = excluded.minimum_cents,
  booking_fee_cents       = excluded.booking_fee_cents,
  cancellation_fee_cents  = excluded.cancellation_fee_cents,
  night_surcharge_pct     = excluded.night_surcharge_pct,
  airport_surcharge_cents = excluded.airport_surcharge_cents,
  is_active               = excluded.is_active;

-- ----------------------------------------------------------------------------
-- 4. REGOLE DI COMPLIANCE - baseline Italia
--    (l'app nasce per l'Australia: qui adattiamo i documenti all'Italia)
-- ----------------------------------------------------------------------------
insert into public.compliance_rules
  (country, state, applies_to, doc_type, is_required, validity_window_days, notes, operator_id)
values
  ('IT', null, 'driver',  'licence_front', true, null, 'Patente - fronte', '00000000-0000-0000-0000-000000000001'),
  ('IT', null, 'driver',  'licence_back',  true, null, 'Patente - retro', '00000000-0000-0000-0000-000000000001'),
  ('IT', null, 'driver',  'authority',     true, 365,  'Licenza taxi / NCC', '00000000-0000-0000-0000-000000000001'),
  ('IT', null, 'driver',  'photo',         true, null, 'Foto identificativa', '00000000-0000-0000-0000-000000000001'),
  ('IT', null, 'driver',  'medical_cert',  true, 730,  'Certificato medico', '00000000-0000-0000-0000-000000000001'),
  ('IT', null, 'vehicle', 'insurance',     true, 365,  'RCA / assicurazione', '00000000-0000-0000-0000-000000000001'),
  ('IT', null, 'vehicle', 'authority',     true, 365,  'Autorizzazione / licenza veicolo', '00000000-0000-0000-0000-000000000001'),
  ('IT', null, 'vehicle', 'coi',           true, 730,  'Revisione ministeriale', '00000000-0000-0000-0000-000000000001')
on conflict (country, coalesce(state, ''), applies_to, doc_type) do update set
  is_required          = excluded.is_required,
  validity_window_days = excluded.validity_window_days,
  notes                = excluded.notes;

commit;

-- ============================================================================
-- 5. PROMUOVI L'UTENTE ADMIN  (esegui DOPO aver creato l'utente dal pannello)
--
--   Authentication -> Users -> Add user
--   email: la-tua-email@dominio.it
--   password: una password robusta
--   flag "Auto Confirm User"
--
-- Poi scommenta e adatta:
--
-- update public.users
--    set role = 'operator_owner', display_name = 'Admin'
--  where email = 'la-tua-email@dominio.it';
--
-- ============================================================================
-- 6. (FACOLTATIVO) CREA UN AUTISTA DI PROVA
--
--   1) Authentication -> Users -> Add user, con "User Metadata":
--        { "role": "driver", "display_name": "Autista Trial" }
--      (cosi' il trigger crea anche la riga in driver_profiles)
--   2) Poi approva l'autista e crea un veicolo:
--
-- update public.driver_profiles
--    set status = 'approved',
--        licence_number = 'MI1234567X',
--        licence_expiry = current_date + interval '2 years'
--  where user_id = (select id from public.users where email = 'autista@dominio.it');
--
-- insert into public.vehicles
--   (operator_id, rego, make, model, year, color, vehicle_type,
--    seat_capacity, fuel_type, status)
-- values
--   ('00000000-0000-0000-0000-000000000001',
--    'AB123CD', 'Fiat', 'Tipo', 2022, 'Bianco', 'sedan',
--    4, 'hybrid', 'active');
-- ============================================================================
