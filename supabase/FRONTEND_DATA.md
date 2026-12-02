# Shared frontend and AI dataset

`adapters/import-frontend-data.sql` imports the synthetic values from
`sberbank-app/app/src/data/mock.ts`: company, three account baselines, eight
operations, seven document fixtures, counterparties and reference catalogs.
`adapters/frontend-data-api.sql` connects this dataset to the existing bank API.

The frontend gets its account balances, operations, documents and catalogs from
the authenticated dashboard. It no longer reads financial fixtures directly
from JavaScript. AI search uses those same PostgreSQL transfers, including
incoming transactions; the balance response lists all three currencies.
A repeated USD operation selects and debits a USD account, not the BYN account.

Each visitor has isolated account records. The one-time upgrade changes the demo
baseline to 148320.55 BYN, 12480 USD and 3205.40 EUR while preserving the visitor's
existing BYN debit/credit relative to the previous baseline. Refreshing or
re-importing does not reset balances. Existing user-created transfers and the
provided historical bank fixtures are retained and appear in both UI and search.

The seven imported document fixtures retain their original demo statuses. They
are historical example documents, not automatic approvals or new transfers.
Reference exchange rates are labeled educational; no live-rate feed was added.
All accounts and transactions remain synthetic.

Verification: 41 local tests, a production build and live Supabase/OpenRouter
checks recorded in `frontend-data-validation.json`.
