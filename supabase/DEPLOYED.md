# Current deployment checkpoint

Project: `ldnzybbqbsoholaajuct` (Hackaton / vadarod-hackathon).

- Existing core schema inspected: 3 provided profiles, 3 provided accounts, 41 transfers, 7 planned payments, synthetic profiles only.
- Existing bank data, balances, vault and banking functions preserved.
- Supplemental application adapter deployed. Source: `adapters/existing-bank.sql`.
- `finpilot` Edge Function deployed from the source modules via the deterministic bundle helper.
- Server validates bearer tokens via `auth.getUser`; legacy-secret-only gateway verification is disabled.
- Anonymous demo sessions enabled.
- Live authenticated dashboard returned HTTP 200, one isolated account, 28 historical operations and source balance 18450.75 BYN.
- Model setting and allowed frontend origins configured.
- Active OpenRouter key configured in this project's Secrets. Real classification and database responses verified; no private key is stored in Git.
- GitHub Connector installed for this repository only, with the owner's approval. Write access verified.
- Live backend checks passed: balance through OpenRouter, exact recipient search, repeat rent with forecast, concurrent confirmation with one debit, new 100 BYN draft, cancellation.
- Frontend publication and browser verification are pending for this source snapshot.
- `adapters/profile.sql` adds the visitor profile (name, UNP, phone from `core.persons`) to `core.web_snapshot`. Apply it in the project SQL editor so the interface shows the database profile; until applied, the frontend falls back to the static demo identity.
- `adapters/repair-finpilot-api.sql` restores the repo-tested `public.finpilot_api`: the live copy diverged and stopped returning the synthetic source operations to new visitors (fresh sessions see 0 operations; search/repeat answer "nothing found"). Apply it in the SQL editor, then `adapters/profile.sql`.

Dashboard: https://supabase.com/dashboard/project/ldnzybbqbsoholaajuct/functions/finpilot/details
Secrets: https://supabase.com/dashboard/project/ldnzybbqbsoholaajuct/functions/secrets
