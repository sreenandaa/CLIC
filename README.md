# CLIC Django API

The Django API serves the Flutter campus-events app. PostgreSQL is used for
local and hosted environments; the current project does not include a live API
host or a media-upload provider.

## Local setup

From this directory, create and activate a virtual environment, install the
requirements, then copy the example environment file:

```powershell
py -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
```

Edit `.env` with the local PostgreSQL credentials. Keep `.env` private; only
the placeholder `.env.example` belongs in source control. Create the local
schema and a bootstrap administrator:

```powershell
python manage.py migrate
python manage.py createsuperuser
python manage.py runserver 0.0.0.0:8000
```

When creating the bootstrap administrator, use the same value for its username
and email because staff sign-in uses email. Use `/admin/` to seed chapters,
categories, and venues. The administrator can then create chapter-head,
approver, and administrator accounts in the app.

The `migrate` command has not been run against the local development database
as part of this integration. Run it after confirming that `.env` points at the
intended database.

## API contract

| Endpoint | Access | Purpose |
| --- | --- | --- |
| `GET /api/events/` | Public | Published feed; authenticated staff see the events allowed for their role |
| `POST /api/token/` | Public | Obtain JWTs using `email` and `password` |
| `POST /api/token/refresh/` | Refresh token | Rotate JWTs |
| `GET /api/me/` | Staff | Current staff profile and role |
| `POST /api/logout/` | Staff | Blacklist refresh token and record logout activity |
| `/api/admin-users/` | Administrator | Create and manage staff accounts |
| `/api/access-logs/` | Administrator | Inspect recorded login/logout actions and client address |
| `/api/workflow-settings/` | Administrator | Read or update final-approval and fast-track rules |
| `/api/categories/`, `/api/venues/`, `/api/chapters/` | Public read; administrator write | Catalog data for event and account forms |

Chapter heads create, edit, resubmit, and delete their own eligible events.
Approvers can approve, return with a memo, or reject with a memo. Administrators
can publish approved events, optionally fast-track eligible events, and choose
one featured published event. Workflow settings are enforced by the API, not
just the app.

The Flutter UI maps backend roles as follows: `CHAPTER_HEAD` to chapter head,
`APPROVER` to reviewer, and `ADMIN` to administrator.

Flutter web may choose a random localhost port. For local development, set
`CORS_ALLOWED_ORIGIN_REGEXES=^https?://(localhost|127\.0\.0\.1)(:\d+)?$` in
`.env`, or use a fixed web port listed in `CORS_ALLOWED_ORIGINS`. Remove the
local-origin regex in production and allow only the deployed frontend's exact
HTTPS origin.

## Checks

```powershell
python manage.py check
python manage.py makemigrations --check --dry-run
python manage.py test events accounts chapter catalog
python manage.py check --deploy
```

Resolve all deployment-check warnings before exposing the API publicly.

## Production configuration

Set environment values through the deployment platform, not a committed file:

- `DEBUG=false`
- A unique, high-entropy `SECRET_KEY`
- Exact backend `ALLOWED_HOSTS`
- PostgreSQL `DATABASE_URL` (or the individual `POSTGRES_*` settings)
- Exact Flutter web `CORS_ALLOWED_ORIGINS` and `CSRF_TRUSTED_ORIGINS`
- `SECURE_SSL_REDIRECT=true` and a non-zero `SECURE_HSTS_SECONDS` after HTTPS
  is working end to end
- `TRUST_PROXY_SSL=true` only when a trusted reverse proxy overwrites the
  forwarded-protocol header

Access-log addresses currently come from Django's `REMOTE_ADDR`. Behind a
reverse proxy this may be the proxy address; configure client-IP forwarding
only in conjunction with the selected host's trusted-proxy configuration.
Posters are referenced by URL, so production poster hosting and any upload
workflow must be selected separately.
