# API Auth Agent Notes

## Scope

This module owns authentication and session-related API flows in `com.weunite.api.auth`.

## Responsibilities

- Expose authentication endpoints for login and token lifecycle.
- Coordinate credential validation and token issuing through auth services.

## Does not own

- User profile CRUD.
- Authorization policy definitions from `common/security`.
- Non-auth business domains.

## Key entrypoints

- `controller/AuthController.java`
- `service/AuthService.java`

## Core use cases

- Authenticate user credentials.
- Issue and refresh access context.
- Return auth payloads aligned with existing API contracts.

## Working rules

- Keep auth controller thin and delegate business logic to service.
- Preserve auth response contracts unless a product/API change is explicit.
- Reuse shared security components from `common`, do not duplicate.

## Brute-force protection

- `service/AuthRateLimiter` limits the unauthenticated endpoints in 15-minute windows, per account (username/e-mail) and per client address, and answers 429 with `Retry-After` (`TooManyRequestsException`). Account keys deliberately ignore the IP (easy to rotate, or the proxy's).
- It is in-memory: with several API instances the limits multiply by the instance count. An exact limit needs a shared store.

## Password reset contract

- `POST /api/auth/reset-password` with `{email, code, newPassword}` is the supported reset: the code only counts for the user of that e-mail (constant-time compare, 10-minute expiry, single use) and attempts are limited per e-mail and per IP like the other code checks.
- **Deprecated:** `POST /api/auth/reset-password/{code}` finds the user by the code alone. Remove it (controller method, `AuthService.resetPassword`, its `SecurityConfig` matcher, the global/IP limiter entries) once web and mobile have migrated to the endpoint above.

## Code checks contract

- `POST /api/auth/verify-email` and `POST /api/auth/verify-reset-token` take `{email, code}` in the body (the e-mail no longer travels in the path). Same rules as the reset: constant-time compare, 10-minute expiry, single use (`verify-email` consumes the code; `verify-reset-token` does not, the final reset does), a code only counts for the user of that e-mail, unknown e-mail looks like a wrong code, and attempts share the per-e-mail/per-IP limiter (429).
- **Deprecated:** `POST /api/auth/verify-email/{email}` and `POST /api/auth/verify-reset-token/{email}` (body `{verificationToken}`). Remove them (controller methods and their `SecurityConfig` matchers) once web and mobile have migrated.

## Validation

- `pnpm --filter @weunite/api test`
- `pnpm --filter @weunite/api build`

## Keep this file updated when

- Auth endpoints or payload contracts change.
- Token/session strategy ownership changes.
