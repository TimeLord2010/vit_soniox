## 1.0.2

- Fix: `TranscriptionToken.fromMap` no longer crashes when the numeric fields are absent. Translated tokens (`translation_status: "translation"`) carry no `confidence`/`start_ms`/`end_ms`, and the raw casts threw `type 'Null' is not a subtype of type 'num'` for every translation event, losing the whole message.

## 1.0.1

- Fix: Soniox error responses (int `error_code`) are now emitted on `errors` instead of being dropped as empty transcriptions.
- Fix: a failed `connect` is reported on `errors` and no longer leaves the session stuck in `isConnecting`.

## 1.0.0

- Initial version.
