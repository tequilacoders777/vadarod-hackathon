# Production target: provided bank database

Use project `ldnzybbqbsoholaajuct` (Hackaton / vadarod-hackathon). Its existing `core` and `iban_vault` schemas are the source of truth. Do not apply the empty-database bootstrap migrations to this project.

The supplemental `supabase/adapters/existing-bank.sql` has been applied. It preserves the provided profiles, account balances, transfers, banking triggers, IBAN vault and existing function permissions. It adds visitor-to-demo-account mapping and a service-only RPC for the Edge Function, and permits `external_api` as an honest model-location audit label.

The client includes public connection coordinates for this project in `src/lib/public-config.ts`. These are intended for browsers; service-role and model secrets remain on the server. Optional Vite environment settings override this configuration.

Current setup:

- Banking adapter and `finpilot` Edge Function are deployed in the provided project.
- Anonymous demo sessions are enabled; every visitor receives an isolated demo account using the actual synthetic source balance.
- Model: `openai/gpt-4.1-mini` through OpenRouter.
- The active key is configured as `OPENROUTER_API_KEY` in this project's Edge Function Secrets. Replace it only in server secrets.
- `OPENROUTER_MODEL` and `ALLOWED_ORIGINS` are already configured.
- Frontend build root: `sberbank-app/app`, build: `npm run build`, output: `dist`.
- The original n8n workflows remain separate. This backend executes banking orchestration in Supabase Edge Functions and PostgreSQL.

Checks:

```sh
cd sberbank-app/app
npm ci
npm run test:bank
npm run check:edge
npm run build
```

The migration tests preserve all 41 preloaded transfers and all original balances. The live provided-project dashboard responds with HTTP 200 and returns data from PostgreSQL. Real model calls and the core payment lifecycle have been checked against this project. The production UI is verified after GitHub publication.

For browser-editor deployment, `node scripts/bundle-edge.mjs` creates `supabase/.temp/finpilot.ts` from the three source modules. It contains no private keys.

---

## Empty-database bootstrap reference

# FinPilot: Supabase backend and OpenRouter

The existing mobile interface is preserved. Account balances, operations, documents, drafts, confirmations and audit now come from PostgreSQL through a Supabase Edge Function. The browser does not simulate responses. Missing backend configuration is reported explicitly.

All financial records are synthetic. Executed means accepted by this educational database, with no connection to a bank or transfer of real money.

## Production setup

1. Create a separate Supabase project and enable **Authentication → Sign In / Providers → Anonymous Sign-Ins**. Each visitor receives a separate persisted demo account. Enable abuse protection for a public event; the backend caps each user at 100 model requests a day.
2. Apply all files in `supabase/migrations` in order. They adapt `bd/script2bank_core.sql` for managed PostgreSQL, retaining its relational model, confirmation triggers and synthetic fixtures. The original scripts stay unchanged. There is no second physical vault database; only masked synthetic account references are used by this app.
3. Add `OPENROUTER_API_KEY` in **Edge Functions → Secrets**. Set `OPENROUTER_MODEL=openai/gpt-4.1-mini` and `ALLOWED_ORIGINS=https://vadarod-hackathon-pi.vercel.app,http://localhost:3000` (adjust if the production domain changes). Never put the model key or service-role key in Vite environment variables or Git.
4. Deploy the `finpilot` Edge Function. `verify_jwt=false` is intentional: the handler verifies the bearer token with `auth.getUser()` before any database request. The browser cannot supply a user ID or call the privileged database RPC directly. The function selects the identity from the verified session.
5. Set **Vercel → Environment Variables**: `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` (public publishable/anon browser key). Root directory: `sberbank-app/app`; build: `npm run build`; output: `dist`. Redeploy after setting these variables.
6. Verify on the public site: open a demo account → search “Найди последний платёж ООО «Альфа»” → repeat rent and forecast → inspect the card → confirm → check balance and document → repeat the same confirmation (no second debit). In a second browser session the balance must stay independent. Check cancellation and timeout.

Example CLI commands after linking the intended project:

```sh
supabase db push
supabase secrets set --env-file /path/to/private/backend.env
supabase functions deploy finpilot
```

The production model is GPT-4.1 mini through OpenRouter. Inference is bounded to 400 output tokens. The provider classifies a request into a strict schema; database queries, exact amounts, recipients, calculations and confirmations are validated by server code. Raw bank balances, passports and account identifiers are not sent to the model. No silent fallback to fake responses occurs on model failures.

The original n8n workflows are not connected to this deployment yet. This version runs the banking orchestration in the Supabase Edge Function and PostgreSQL; it does not claim to execute through n8n.

## Checks

```sh
cd sberbank-app/app
npm ci
npm run test:bank
npm run build
```

Database tests execute the migrations and payment lifecycle on real PostgreSQL through PGlite. Model transport tests use stub responses; a successful production model call must still be verified with the owner's API key.
