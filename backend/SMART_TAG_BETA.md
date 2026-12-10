# Smart Tag beta API contract

The user approved a beta with editable suggestions and subtle confidence
information. `smart_tag_release.json` enables that release independently of the
model's evaluation policy. Restart the API after changing this file.

The saved `classification_policy.json` remains unchanged: its disabled validated
deployment flag and measured outcomes still describe the evaluation result.
Runtime `/health` reports `deployment_enabled: true`, `release_stage: beta`,
`validated_deployment_enabled: false`, and `smart_tag_requires_confirmation: true`.
This enables the API locally; no hosted deployment has happened.

On an explicit Smart Tag tap, POST `/api/ai/predict` with `name`, PHP `amount`
(Flutter centavos divided by 100), and wallet type `solo` or `group`.
Suggestions return `action: suggest`, `release_stage: beta`, and
`requires_confirmation: true`. An explicit `selected_category` remains authoritative
and returns `action: manual`; its confidence kind is `manual_choice`, not a model
accuracy score. Low-confidence or generic descriptions still return
`action: choose_category`. Confidence thresholds and evidence checks are retained.

Mobile presentation and behavior:

- Label the button `Smart Tag` with a small `Beta` badge.
- Show one editable suggested category. The user must accept it or select another
  before saving a category; never silently replace a manually chosen category.
- If shown, confidence belongs in small secondary text, such as
  `Beta · confidence 72%`, with accessible contrast. It is an informational model
  score, not a measured chance that this particular suggestion is correct. Do not
  use warning colors, a large gauge or a blocking confidence dialog.
- Changing the description invalidates an outstanding suggestion. Ignore stale
  responses; do not apply a result to a different description or wallet.
- Keep category selection and saving usable if the API times out or is offline.
- Do not use age as evidence for ambiguous words such as maintenance. Suggestions
  may be wrong; user correction remains available.

The current Flutter transaction form does not yet call this API. These mobile
requirements are a handoff for issues #11-#13, not a claim of completed app/API
integration. A running prediction endpoint can be demonstrated through Swagger;
call the mobile feature integrated only after its real HTTP flow is implemented
and tested. No SQLite schema changes are needed for the agreed category-prefix
approach. No new category names or accuracy claims were introduced.

To disable experimental suggestions, set release `enabled` to false and restart.
With the current saved validation policy, requests then return Choose category.
Retraining does not itself grant beta approval; this separate release decision
survives regenerated evaluation artifacts. The model/policy SHA256 must still match.
