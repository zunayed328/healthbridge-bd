# Admin API Security

## Authentication and authorization

Admin endpoints require an `Authorization: Bearer <JWT>` header. The token
identifies a user by its `sub` claim, and the backend eagerly loads that
user's role from PostgreSQL. `require_admin` rejects inactive users and every
role other than `admin` with HTTP 403. Missing, malformed, expired, or
unknown tokens return HTTP 401 with `WWW-Authenticate: Bearer`.

The protected endpoints are:

- `GET /api/v1/admin/stats`
- `GET /api/v1/admin/suspicious-reports`
- `POST /api/v1/admin/reports/{report_id}/confirm`
- `POST /api/v1/admin/reports/{report_id}/dismiss`

Confirm and dismiss decisions record the acting admin and create an
`AuditEvent` without storing passwords, tokens, or other sensitive data.
Public registration always assigns the `patient` role.

## Known limitations

- Login has no rate limiting.
- Multi-factor authentication is not implemented.
- The web dashboard keeps its access token in `sessionStorage`; production
  should use httpOnly cookies.
- JWTs have no revocation mechanism.
- Federated metrics are offline simulation results, not a live network.
- The passport serial scan log is in memory and resets on backend restart.
