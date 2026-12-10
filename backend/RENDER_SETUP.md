# Render Free setup for Keepr Smart Tag

The deployment files are prepared locally. No commit, push or deployment has
happened. Use the existing Render service if you already created one; do not
create another service just to apply render.yaml.

## What will be deployed

- Prepared `artifacts/classifier.joblib` (about 14 MB), now allowed into Git.
- Its matching `classification_policy.json` and separate `smart_tag_release.json`.
- Runtime modules and the PSA CSV. No training, database or model download at build/start.
- Pinned runtime dependencies in `requirements-runtime.txt`; training/chart packages
  stay in `requirements.txt` for local report work.

The classifier contains learned vocabulary/coefficients, not app credentials or
wallet records. Include the prepared artifact with its matching policy in the
same future commit. Do not force-add secrets or archived files. Retraining means
updating the artifact, policy, metrics and compatible runtime pins together.

## Existing Render dashboard service

1. Open the service's **Settings**. Connect the intended Keepr GitHub repository
   and branch when the reviewed changes are eventually pushed.
2. Set **Root Directory** to `backend` and runtime/language to **Python 3**.
3. Set **Build Command** to:

   ```sh
   pip install -r requirements-runtime.txt && python verify_deployment.py
   ```

4. Set **Start Command** to:

   ```sh
   uvicorn main:app --host 0.0.0.0 --port $PORT --workers 1
   ```

5. Set **Health Check Path** to `/health`.
6. Select the **Free** compute plan. Do not add a database or persistent disk.
7. Set **Auto-Deploy** to **Off**. Changing the local Blueprint alone does not
   modify an existing dashboard-managed service.
8. Under **Environment**, set:

   | Key | Value |
   | --- | --- |
   | OPENBLAS_NUM_THREADS | 1 |
   | OMP_NUM_THREADS | 1 |
   | MKL_NUM_THREADS | 1 |
   | PYTHONUNBUFFERED | 1 |

9. Remove an old `PYTHON_VERSION` override if present. `.python-version` selects
   Python **3.12**, using Render's available patch version; the local verification
   used 3.12.10. If Render requires an explicit environment override in your
   existing setup, use a currently available full 3.12.x version and recheck logs.
   No API key, secret, API URL or manually configured PORT is required by Keepr.
10. Save settings, but **do not trigger a deploy yet**. The new files are only
    local until you separately approve a commit/push.

If a dashboard action offers **Save, rebuild, and deploy**, defer that action
until deployment is authorized. Some service settings can initiate a deploy.

## Alternative: new service through Blueprint

The root `render.yaml` defines a Python Free web service in Singapore, backend
root, manual deploys, one worker, health path, commands and thread limits.
Use it only when intentionally creating/managing a service through a Blueprint.
Creating/syncing a new Blueprint can initiate its first deployment even though
future automatic deploys are disabled. It is not a step performed in this session.

## When commit/push and deployment are approved

1. Confirm the pushed commit contains the model, policy, Smart Tag config, runtime
   modules, PSA CSV, dependency pins, `.python-version` and preflight script.
   A push of source code alone will fail if the classifier is missing.
2. Open the existing service and choose **Manual Deploy > Deploy latest commit**.
3. Build logs must end with preflight `status: passed`, the classifier hash, and
   `release_stage: smart_tag`. A mismatch is a real blocker; do not bypass verification.
4. Startup should show Uvicorn listening on `0.0.0.0` and Render's assigned port.
5. Open `https://YOUR-SERVICE.onrender.com/health`. Expect:

   ```json
   {
     "status": "ok",
     "model_loaded": true,
     "deployment_enabled": true,
     "validated_deployment_enabled": false,
     "release_stage": "smart_tag",
     "smart_tag_requires_confirmation": true
   }
   ```

   After this update, also check `runtime.python` is 3.12.x,
   `runtime.scikit_learn` is 1.10.0 and `classifier_sha256` matches the build log.
   Additional category/anomaly metadata is normal. Smart Tag approval does not claim
   independent accuracy validation.
6. Open `/docs`, then POST `/api/ai/predict` with:

   ```json
   {"name": "Jollibee chickenjoy", "amount": 150, "wallet_type": "solo"}
   ```

   Expect category Food, action suggest, release_stage Smart Tag and
   requires_confirmation true. Confirm a manual Transport selection stays
   Transport, and GCash payment returns choose_category.
7. Test DS locations and an insights request. Live CPI may fall back; that is
   explicitly marked and does not prevent using the expense form.
8. Record the real URL, hosted latency, cold-start behavior and memory use. A
   Linux wheel-resolution check is not a hosted smoke test or a memory guarantee.

Only after hosted smoke tests should the mobile member use the URL through
`KEEPR_API_URL`. The current Flutter form has no Smart Tag HTTP integration yet.
Keep tap-only suggestions, editable categories, explicit confirmation, subtle
confidence text and local saving when requests fail.

## Free-hosting limits and fallback

Render documents idle spin-down after 15 minutes, approximately one minute to
wake, and an ephemeral filesystem. Treat this as a course/demo Smart Tag. Open health
before a demo; do not repeatedly ping just to prevent sleep. Keep wallet data in
the phone's existing SQLite, and manual/offline saving during a cold start.

If hosting fails or exceeds Free resources, retain the laptop/LAN fallback rather
than choosing a paid plan. Never interpret local 2.6 ms inference as hosted latency.

## Local checks completed before deployment

- Preflight passed from the same `backend/` working directory Render will use.
- Pinned dependency closure resolved for Linux CPython 3.12 binary wheels.
- This checks dependency availability; Linux/Render execution remains to be tested.
- Current classifier/policy hash matches the existing QA artifact.
- Runtime does not import train_models or execute training.
- Build/runtime verification creates no model, wallet database or remote service.

Sources checked 10 December 2026:
[FastAPI setup](https://render.com/docs/deploy-fastapi),
[Python version precedence](https://render.com/docs/python-version),
[Free-service limits](https://render.com/docs/free),
[Blueprint fields](https://render.com/docs/blueprint-spec).
