## 1.0.1

- Fix: Soniox error responses (int `error_code`) are now emitted on `errors` instead of being dropped as empty transcriptions.
- Fix: a failed `connect` is reported on `errors` and no longer leaves the session stuck in `isConnecting`.

## 1.0.0

- Initial version.
