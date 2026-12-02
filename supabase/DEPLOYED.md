# Current deployment checkpoint

Project: `ldnzybbqbsoholaajuct` (Hackaton / vadarod-hackathon).
Frontend: https://vadarod-hackathon-pi.vercel.app/

- Database remains on the provided Supabase project. Original synthetic bank records and source balance were preserved.
- `restore_demo_history_and_profile` migration restores source history and the visitor profile while retaining the live audit, explanation, expiry and confirmation implementation. Replay source: `adapters/restore-demo-history.sql`. Earlier `repair-finpilot-api.sql` and `profile.sql` are historical alternatives; do not apply them over this version.
- New anonymous visitors receive an isolated account, source balance 18450.75 BYN and 28 historical operations. Planned-payment forecasts use the visitor's schedule or the supplied synthetic schedule when the visitor has none.
- Edge Function `finpilot` version 19 deployed from source modules. Both published frontend origins are explicitly allowed. `ALLOWED_ORIGINS` may add extra origins. Foreign origins return 403; unauthenticated requests return 401.
- Server validates every bearer token via `auth.getUser`. Browser roles cannot execute `public.finpilot_api`; only the server role can. RLS stays enabled.
- OpenRouter uses `openai/gpt-4.1-mini`. The active model key remains in server Secrets; no private key is in source control or the browser bundle.
- Frontend validates complete dashboard data before opening banking screens and handles direct or enveloped snapshots. Backend replies are displayed intact; source references no longer erase search results.
- Local checks: 36 passing tests, Edge TypeScript check and production build.
- Live checks from the Vercel origin: 12 passing groups using real Supabase, PostgreSQL and OpenRouter. Includes search, rent repeat and forecast, exactly-once concurrent approval, 100 BYN draft, cancellation, explanation, audit and visitor isolation. Details: `live-validation.json`.
- Payments remain synthetic; no real bank transfer is performed.

Dashboard: https://supabase.com/dashboard/project/ldnzybbqbsoholaajuct/functions/finpilot/details

- `adapters/demo-romashka.sql` adds the synthetic supplier ООО «Ромашка» and one masked account, without changing existing counterparties or creating fictitious executed transfers.
- Payment clarification preserves validated fields across purpose-only, amount-only and numbered answers. Ruble abbreviations `р`, `р.`, `рублей` are accepted in the app's BYN context; explicit foreign currencies still require clarification.
- Six live Romashka scenario checks passed, including the exact messages from the screenshots, database operation/document persistence after approval, and cancellation without debit. Details: `romashka-validation.json`.

## Shared frontend dataset

- Imported frontend company, 3 accounts, 8 operations, 7 documents and reference catalogs. Screens and AI now use Supabase as their shared data source. See `FRONTEND_DATA.md`.
- Fresh demo baselines: 148320.55 BYN, 12480 USD, 3205.40 EUR. Existing visitor spending is preserved by a one-time migration; later refreshes never reset balances.
- Current checks: 41 local tests, build, and the live checks in `frontend-data-validation.json`.
