# BuhosPro — Concreting Services Booking and Quotation System

A Nuxt + Supabase application for estimating concreting jobs, submitting customer requests, issuing quotations, recording payments, scheduling crews, and sharing job progress.

## Stack
- Nuxt 4 / Vue 3 / TypeScript
- Supabase Auth, PostgreSQL, Row Level Security and private Storage
- pnpm
- Vercel deployment

## Requirements
- Node.js 22+
- pnpm 11+
- Git
- Supabase project (Southeast Asia / Singapore is recommended for Philippine users)

## Quick start

1. Create a Supabase project.
2. Copy `backend/.env.example` to `backend/.env` and fill in the project URL and **secret** key. Keep the secret key backend-only.
3. In `backend/`, run `pnpm install`, `pnpm supabase login`, `pnpm supabase link --project-ref YOUR_PROJECT_REF`, then `pnpm db:push`.
4. Copy `frontend/.env.example` to `frontend/.env` and fill in the project URL and **publishable** key (never the secret key).
5. In `frontend/`, run `pnpm install` then `pnpm dev`; open http://localhost:3000.
6. Sign up using `/login`. Promote the first admin after signup: in `backend/`, run `pnpm make-admin your@email.com`.
7. Optional starter data: fill the six `SEED_...` values in `backend/.env`, then run `pnpm seed` to create three demo accounts, six sample services and a sample crew.

## Estimate formula
- Area (m²) = length × width × pieces
- Volume (m³) = area × thickness (cm) / 100
- Price = max(volume × service rate, minimum charge)
- Materials = volume × mix factor × 1.05 (5% waste allowance)

Default Philippine estimating factors per m³ (40-kg cement bags): AA 12; A 9; B 7.5; C 6. Sand 0.5 m³ and gravel 1.0 m³ for each mix.

## Roles
- Visitor: public service list and estimator.
- Customer: request work, respond to quote, view schedule/payments/progress.
- Foreman: view assigned crew work, advance job status and post updates/photos.
- Admin: manage services, crews, users, quotes, payments and scheduling.

## Security notes
- Never commit `.env` files.
- The Supabase secret key bypasses RLS; it belongs only in `backend/.env`.
- Frontend uses only the publishable key.
- Photo storage is private; access is via short-lived signed URLs.
- Replace sample company details and rates before real customer use. Add a privacy notice compliant with the Philippine Data Privacy Act (RA 10173).

## Deploy
Push the repository to GitHub. In Vercel, import it and set the Root Directory to `frontend`. Add `NUXT_PUBLIC_SUPABASE_URL` and `NUXT_PUBLIC_SUPABASE_KEY` as environment variables, then deploy. Configure Supabase Auth Site URL and Redirect URLs for your deployed domain.

## Important
This package is configured for your own Supabase project. It does not include credentials, an already-provisioned database, or a deployed website. See `SETUP.md` for the step-by-step setup checklist.
# buhospro
