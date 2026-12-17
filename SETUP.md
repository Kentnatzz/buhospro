# Setup checklist

## 1. Create Supabase
Create a project at https://supabase.com. Select Singapore for Philippine users. Save the database password securely. In Project Settings → API Keys, copy the Project URL, publishable key, and secret key.

## 2. Backend configuration
```bash
cd backend
cp .env.example .env
pnpm install
pnpm supabase login
pnpm supabase link --project-ref YOUR_PROJECT_REF
pnpm db:push
```
Paste your URL and secret key into `backend/.env`. Do not put the secret key in the frontend or Vercel.

## 3. Frontend configuration
```bash
cd ../frontend
cp .env.example .env
pnpm install
pnpm dev
```
Use only the Supabase publishable key in `frontend/.env`.

## 4. First admin
Sign up through `/login`, confirm the email if enabled, then from `backend/` run:
```bash
pnpm make-admin your@email.com
```
Log out and back in. Admins can assign foreman roles in the Users page.

## 5. Optional demo data
Configure all six `SEED_...` entries in `backend/.env`, then run `pnpm seed`. Use your own test emails and strong passwords.

## 6. Deploy
Push the project root to GitHub. Import the repository in Vercel and set Root Directory = `frontend`. Add the two `NUXT_PUBLIC_...` variables. In Supabase Authentication URL Configuration, add your production URL and `/confirm` redirect.

## 7. Before launch
- Replace sample company details in `frontend/app/app.config.ts`.
- Update rates, minimum charges and services in Admin → Services.
- Remove demo records/accounts or keep them for staff training.
- Re-enable email confirmation if it was disabled during testing.
- Publish a privacy notice and instruct staff not to photograph faces or house numbers.
- Confirm estimate rates with your actual operating costs. The estimator is not a final quote.
