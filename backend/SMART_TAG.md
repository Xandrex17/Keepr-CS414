# Smart Tag API and mobile presentation contract

Smart Tag provides editable suggestions and subtle confidence information.
`smart_tag_release.json` enables that release independently of the
model's evaluation policy. Restart the API after changing this file.

The saved `classification_policy.json` remains unchanged: its disabled validated
deployment flag and measured outcomes still describe the evaluation result.
Runtime `/health` reports `deployment_enabled: true`, `release_stage: smart_tag`,
`validated_deployment_enabled: false`, and `smart_tag_requires_confirmation: true`.
It also reports `runtime.python`, `runtime.scikit_learn` and `classifier_sha256`.
Use Python 3.12 with the pinned sklearn 1.10.0 runtime; incompatible serialized
artifact-version warnings block startup instead of being silently accepted.
The hosted API is configured at `https://keepr-intelligence-api.onrender.com`.
Hosted `/health` reported `release_stage: smart_tag` and the bundled classifier
hash during the December 16 review. Earlier hosted smoke checks cover suggestions,
manual override, ambiguous inputs, DS endpoints and allowance warnings.
See the [QA report](QA_REPORT.md) for the scope of each run.
The user-facing feature name is **Smart Tag**, without a release-stage badge. The internal
release-stage metadata remains separate from UI wording and evaluation evidence.

On an explicit Smart Tag tap, Flutter checks the saved manual category and
built-in exact-name mappings before calling the classifier. For unmatched names,
it posts to `/api/ai/predict` with `name`, PHP `amount` (Flutter centavos divided
by 100), and wallet type `solo` or `group`.
Suggestions return `action: suggest`, `release_stage: smart_tag`, and
`requires_confirmation: true`. An explicit `selected_category` remains authoritative
and returns `action: manual`; its confidence kind is `manual_choice`, not a model
accuracy score. Low-confidence or generic descriptions still return
`action: choose_category`. Confidence thresholds and evidence checks are retained.

Mobile presentation and behavior:

- Label the button `Smart Tag`; do not display a release-stage badge.
- Show one editable suggested category. The user must accept it or select another
  before saving a category; never silently replace a manually chosen category.
- If shown, confidence belongs in small secondary text, such as
  `Confidence 72%`, with accessible contrast. It is an informational model
  score, not a measured chance that this particular suggestion is correct. Do not
  use warning colors, a large gauge or a blocking confidence dialog.
- Changing the description invalidates an outstanding suggestion. Ignore stale
  responses; do not apply a result to a different description or wallet.
- Keep category selection and saving usable if the API times out or is offline.
- Do not use age as evidence for ambiguous words such as maintenance. Suggestions
  may be wrong; user correction remains available.

The Flutter transaction form calls this API on an explicit Smart Tag tap (#11-#13)
and for personal spending checks (#14). A visible suggestion can also be checked
provisionally: that request sends the suggested category as `selected_category`
with the earlier same-category history, so its `manual_choice` response is a
category lock for the check, not a sign that the user confirmed the suggestion.
No SQLite schema changes are needed for the agreed category-prefix approach. No
new category names or accuracy claims were introduced.

To disable experimental suggestions, set release `enabled` to false and restart.
With the current saved validation policy, requests then return Choose category.
Retraining does not itself grant Smart Tag approval; this separate release decision
survives regenerated evaluation artifacts. The model/policy SHA256 must still match.
