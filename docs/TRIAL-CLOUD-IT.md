# Prova di OpenRide sul cloud - guida passo passo (Windows)

Obiettivo: avere in ~30 minuti il **portale admin di OpenRide online**, collegato a un
database Supabase Cloud, con un tuo utente amministratore. Niente Docker, niente server
da gestire.

Stack della prova:

```
Portale admin (Next.js)  -->  Vercel (gratis)
        |
        v
Supabase Cloud (database + login + storage + funzioni)  -->  Frankfurt (EU)
```

App mobili: facoltative per la prova, vedi Fase 7.

---

## Fase 0 - Cosa serve (e cosa e' gia' pronto)

| Requisito | Stato |
|---|---|
| Node 22 | OK (v22.17.0) |
| pnpm | OK (installato) |
| Account Supabase | da creare (gratis) |
| Account Vercel | da creare (gratis, serve login GitHub) |
| Account GitHub | per il deploy Vercel (o in alternativa Vercel CLI) |

Tutti i comandi si lanciano da:

```
C:\Users\alexn\Desktop\openride\openride-main
```

> Nota Windows: se `pnpm` viene bloccato dalla Execution Policy, usa **`pnpm.cmd`**.
> Lo stesso vale per `npm` -> `npm.cmd`.

---

## Fase 1 - Crea il progetto Supabase Cloud

1. Vai su <https://supabase.com/dashboard> e accedi (GitHub o email).
2. **New project**:
   - Organization: la tua (creane una se ti chiede).
   - Name: `openride-trial`
   - **Database Password**: scegline una robusta e **salvala** (servira' tra poco).
   - Region: **Frankfurt (eu-central-1)** per l'Italia.
   - Plan: Free.
3. Attendi 1-2 minuti che il progetto sia pronto.
4. Annota due valori da **Project Settings -> API**:
   - `Project URL` (tipo `https://abcdefgh.supabase.co`)
   - la chiave **anon public** (se il progetto usa le nuove chiavi, va bene anche
     la **publishable key** `sb_publishable_...`).

> La chiave `anon/publishable` e' pubblica per design: la sicurezza dei dati e'
> garantita dalle regole RLS del database. **Non** usare mai la `service_role`/`secret`
> nel portale admin.

---

## Fase 2 - Carica schema e funzioni nel progetto

Dalla cartella del progetto:

```powershell
pnpm.cmd exec supabase login
pnpm.cmd exec supabase link --workdir infra --project-ref <IL-TUO-PROJECT-REF>
pnpm.cmd exec supabase db push --workdir infra
```

- `<IL-TUO-PROJECT-REF>` e' il codice del progetto (lo vedi nell'URL della dashboard,
  es. `abcdefghijklmnop`).
- `login` apre il browser: autorizza la CLI.
- `link` e `db push` chiedono la **Database Password** della Fase 1.
- Durante il push vedrai dei `NOTICE ... pg_cron unavailable`: e' normale, le funzioni
  di pulizia automatica sono opzionali (le abiliti dopo dal pannello, se vuoi).

Poi carica le edge functions:

```powershell
pnpm.cmd exec supabase functions deploy --workdir infra
```

Se ti chiede Docker: installa Docker Desktop e riprova (le versioni recenti della CLI
di solito non lo richiedono). Per una prima prova del solo portale admin puoi anche
saltare questo comando: le pagine di consultazione funzionano lo stesso.

Chiavi opzionali (pagamenti/email). Per la prova puoi saltarle: i pagamenti vanno in
modalita' "non configurato" senza rompere nulla.

```powershell
pnpm.cmd exec supabase secrets set --workdir infra STRIPE_SECRET_KEY=sk_test_... STRIPE_WEBHOOK_SECRET=whsec_...
```

---

## Fase 3 - Dati minimi (operatore, tariffe, compliance)

Nel pannello Supabase: **SQL Editor -> New query**, incolla il contenuto di:

```
infra/supabase/trial_seed.sql
```

Prima di eseguirlo, modifica in cima al file i tuoi dati (nome, email, telefono).
Poi premi **Run**. Lo script e' idempotente: puoi rilanciarlo.

Cosa crea: operatore, configurazione dispatch, due tariffe in euro, regole di
compliance italiane. **Non** crea utenti demo.

> Non usare `infra/supabase/seed.sql` sul cloud: contiene utenti demo con password
> `demo-password-change-me` e OTP fisso `123456`, pensati solo per lo sviluppo locale.

---

## Fase 4 - Crea il tuo utente amministratore

1. Pannello Supabase -> **Authentication -> Users -> Add user**:
   - Email: la tua email
   - Password: una password robusta
   - Attiva **Auto Confirm User**
   - (Facoltativo) User Metadata: `{"display_name":"Admin"}`
2. Sempre in **SQL Editor**, esegui:

```sql
update public.users
   set role = 'operator_owner', display_name = 'Admin'
 where email = 'la-tua-email@dominio.it';
```

Questo passaggio e' obbligatorio: senza, l'utente esiste ma non vede i dati
dell'operatore (ruolo predefinito = `rider`).

---

## Fase 5 - Configura e prova il portale admin in locale

Crea il file `apps/admin/.env.local`:

```ini
NEXT_PUBLIC_SUPABASE_URL=https://<IL-TUO-PROJECT-REF>.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=<LA-TUA-ANON-O-PUBLISHABLE-KEY>
```

Avvia:

```powershell
pnpm.cmd install
pnpm.cmd --filter @openride/admin dev
```

Apri <http://localhost:3000>, accedi con la tua email/password e verifica:
dashboard, autisti, veicoli, tariffe, compliance.

Se vedi le pagine vuote: controlla la Fase 4 (ruolo) e che `operator_id` sia valorizzato.

---

## Fase 6 - Metti il portale online su Vercel

### Opzione A - GitHub (consigliata)

1. Installa Git se manca: `winget install --id Git.Git -e`
2. Crea un repository su GitHub (privato va benissimo).
3. Nella cartella del progetto:

```powershell
git init
git add .
git commit -m "OpenRide trial"
git branch -M main
git remote add origin https://github.com/<TUO-UTENTE>/openride.git
git push -u origin main
```

4. Su <https://vercel.com/new> importa il repository:
   - **Root Directory**: `apps/admin`
   - Framework: Next.js (rilevato)
   - Environment Variables (per Production e Preview):
     `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`
5. Deploy. Otterrai un indirizzo tipo `https://openride-xxxx.vercel.app`.

### Opzione B - Vercel CLI (usata per questa prova)

Funziona anche con i monorepo pnpm, a patto di lanciarla **dalla radice del repo**
(il progetto Vercel ha Root Directory = `apps/admin`, la CLI la applica da sola).

```powershell
pnpm.cmd dlx vercel@latest login
pnpm.cmd dlx vercel@latest link --yes --project openride
pnpm.cmd dlx vercel@latest deploy --prod --yes
```

### Deploy gia' eseguito

- URL produzione: <https://openride.vercel.app>
- Le variabili `NEXT_PUBLIC_SUPABASE_URL` e `NEXT_PUBLIC_SUPABASE_ANON_KEY` sono
  impostate sul progetto Vercel (Production).
- Il collegamento GitHub -> Vercel non ha generato deployment automatici, quindi
  **dopo ogni modifica** rilancia `pnpm.cmd dlx vercel@latest deploy --prod --yes`
  dalla radice del repo.

### Dopo il deploy

- In Supabase: **Authentication -> URL Configuration** aggiungi l'URL Vercel tra i
  Redirect URL.
- Ripeti il login sull'URL pubblico. Se le pagine sono vuote, ricontrolla Fase 4.

---

## Fase 7 - (Facoltativo) App mobili per la prova

Le app rider/driver richiedono **Twilio** per l'OTP via SMS: senza account Twilio non
si puo' completare il login da telefono. Per una prova del solo portale, salta questa
fase.

Se hai Twilio + una chiave MapTiler:

1. Crea `apps/rider/.env.local` e `apps/driver/.env.local`:
   ```ini
   EXPO_PUBLIC_SUPABASE_URL=https://<REF>.supabase.co
   EXPO_PUBLIC_SUPABASE_ANON_KEY=<ANON_KEY>
   EXPO_PUBLIC_MAPTILER_KEY=<MAPTILER_KEY>
   ```
2. Avvia `pnpm.cmd --filter @openride/rider dev` e scansiona il QR con **Expo Go**
   (telefono sulla stessa Wi-Fi; se non si connette usa `--tunnel`).
3. Per una app installabile servono build EAS (`eas build`), che richiedono un account
   Expo: rimandabile a dopo la prova.

---

## Fase 8 - Personalizzazione minima

| Cosa | Dove |
|---|---|
| Nome, ragione sociale, email, telefono, valuta, fuso, colore | `infra/supabase/trial_seed.sql` (gia' impostato in Fase 3) |
| Colore portale admin | `apps/admin/tailwind.config.ts` -> `brand` |
| Scritta "OpenRide" nell'admin | `apps/admin/src/app/layout.tsx`, `login/page.tsx`, `(authed)/layout.tsx` |
| Nome/icone app mobili | `apps/rider/app.json`, `apps/driver/app.json` + `apps/*/assets/` |
| Tariffe | pannello admin -> Tariffe, oppure `trial_seed.sql` |

Dopo una modifica al codice: commit + push -> Vercel rifa il deploy da solo.

---

## Problemi comuni

| Sintomo | Causa / rimedio |
|---|---|
| `relation "public.xxx" does not exist` | Fase 2 non completata: rilancia `db push` |
| Login OK ma pagine vuote | Manca il ruolo `operator_owner` (Fase 4) o `operator_id` nullo |
| `db push` chiede password e non la sai | Project Settings -> Database -> Reset password |
| `functions deploy` chiede Docker | Installa Docker Desktop, oppure salta (non serve per l'admin) |
| Progetto cloud "in pausa" | Il piano Free mette in pausa i progetti inattivi per ~7 giorni: riattivalo dalla dashboard |
| `pnpm` bloccato da PowerShell | Usa `pnpm.cmd` |
| Errore CORS sul portale | Controlla che `NEXT_PUBLIC_SUPABASE_URL` sia l'URL del progetto, non `localhost` |

---

## Checklist finale

- [ ] Progetto Supabase creato (region Frankfurt)
- [ ] `db push` completato senza errori
- [ ] `trial_seed.sql` eseguito nell'SQL Editor
- [ ] Utente admin creato e ruolo `operator_owner`
- [ ] `apps/admin/.env.local` compilato
- [ ] Admin funzionante in locale su `localhost:3000`
- [ ] Repository GitHub + progetto Vercel con root `apps/admin`
- [ ] Variabili d'ambiente impostate su Vercel
- [ ] Login funzionante sull'URL pubblico
