# DS and AI final-project checklist

Reviewed 14 December 2026 against the local `ken/dev` code and saved evidence.
Checked boxes mean implementation/artifacts are present, not that tests were rerun
or that the instructor has accepted the submission. Unchecked boxes can mean
unfinished work or evidence unavailable in this checkout.

## Shared requirements

- [x] Extend an existing third-year app: Keepr's base app and original contributors are acknowledged in `README.md`.
- [x] Keep the fourth-year technical contribution centered on reusable Python analysis/AI services and integration with Keepr. No separate new app is needed for this deliverable.
- [ ] Confirm the instructor accepts the scope under “do not make a system/app.” This repository includes the existing Flutter app plus integration changes; show the analysis/API as the fourth-year contribution.
- [ ] Verify separate submission repositories and their final contents. The root README identifies `jimcsy/Keepr-Data-Science-CS-412` for DS and this repository for AI; the DS repository was not inspected in this review.
- [ ] Verify GitHub fork provenance from the third-year repository. A configured remote, copied code or shared Git history alone does not establish a GitHub fork.
- [ ] Record coordination with the third-year group: members/contact, permission or agreement, selected problems, and integration responsibilities. Contributor attribution exists, but coordination evidence was not established here.
- [ ] Prepare an 8–10 minute DS video and an 8–10 minute AI video. One presenter per video is acceptable under the supplied instructions. No final videos were found in this checkout.
- [ ] Consolidate citations and references in both final reports/READMEs and video credits. Dataset identity/source links exist in code and planning documents; a finished bibliography was not established.

## Data Science final project

- [x] Select data relevant to expense tracking: PSA FIES 2023 household expenditure data and World Bank Philippine annual CPI inflation.
- [x] Include the PSA source CSV: `backend/data/psa_fies_2023.csv`.
- [x] Implement cleaning, location/income-group lookup, category mapping and budget-share calculations in `backend/ds_pipeline.py`.
- [x] Support 138 locations and 11 income indicators, including All Income Groups.
- [x] Implement CPI retrieval, caching and labeled fallback in `backend/macro.py`.
- [x] Expose reusable DS endpoints in `backend/ds_routes.py`: locations, benchmarks, macro benchmarks, insights, and live transaction analysis.
- [x] Generate analysis charts: regional budget comparisons, income-decile/Engel's-law comparison, food subcategories, and CPI/purchasing-power illustrations in `backend/artifacts/charts/`.
- [x] Connect comparisons to Keepr through the typed client and Insights sheet.
- [x] Include DS validation/pipeline tests and document data limitations.
- [ ] Assemble the final **Data Science Explorer-style analysis output**: problem, questions, sources, preparation, exploration, figures, numerical findings, interpretation, limitations, conclusions and references. Scripts/charts are present; the final formatted submission was not established in this checkout.
- [ ] Write explicit findings supported by the actual figures/tables: regional differences, income-decile differences, food breakdown and inflation illustration. Do not treat chart filenames or an API endpoint as the completed findings narrative.
- [ ] Record and submit the **Explorer-style video**, 8–10 minutes.
- [ ] Verify that the separate DS repository contains the report, reproducible analysis, required data/source instructions, figures and references.

DS interpretation limits: PSA figures are household/aggregate benchmarks, not
personal spending limits. Annual CPI illustrations are not observed personal
losses over the selected transaction period. Preserve source/rounding caveats.

## AI final project

- [x] Choose and implement a suitable algorithm: balanced Logistic Regression using word and character TF-IDF for transaction-description classification into ten categories (`backend/train_models.py`).
- [x] Identify the source dataset: Hugging Face `DoDataThings/us-bank-transaction-categories-v2` synthetic transactions; include Philippine localization corpora.
- [x] Retain training, localization and evaluation scripts, model/policy artifacts, metrics and confusion-matrix charts.
- [x] Expose inference through FastAPI with validation, manual category override, uncertainty handling and required suggestion confirmation.
- [x] Integrate the classifier into Keepr's Smart Tag flow, with category confirmation and persistence.
- [x] Implement device-only manual-choice memory and exact meal/common-expense rules. These are additional app rules, not classifier accuracy evidence.
- [x] Implement personal spending warnings using prior same-category expenses and IQR rules. These are deterministic heuristics, not a separately validated fraud-detection model.
- [x] Retain saved evaluation results: source-test accuracy 99.23% and macro F1 99.32%; PH accepted regression accuracy 70/74 (94.59%).
- [x] Document that user-round 48/49 (97.96%) is training-exposed regression and cannot establish independent accuracy.
- [x] Provide repository documentation for setup, scripts, implementation, API behavior, results and limitations in `README.md`, `backend/README.md`, `backend/SMART_TAG.md` and `backend/QA_REPORT.md`.
- [x] Retain backend/browser QA artifacts and Flutter integration tests. Latest saved QA checkpoint reports 96 Flutter tests; no tests were rerun for this checklist.
- [ ] Complete the **submission README** with one clear algorithm explanation, dataset provenance/license, preparation/splits, training/evaluation commands, results/limitations, integration walkthrough, contribution attribution, references and video link. Existing material is distributed across multiple files.
- [ ] Complete physical-device checks for the latest shortcut, Insights/unavailable behavior and common-name suggestions. Earlier Smart Tag and spending-warning device checks are documented; they do not cover every later change.
- [ ] Record and submit the **AI algorithm and integration video**, 8–10 minutes.

Additional validation gaps, rather than automatically additional instructor
requirements: independent Philippine evaluation, calibrated confidence evidence,
empirical warning usefulness, hosted memory/cold-start measurement and Apple
runtime checks. Avoid claims of production readiness or independent PH accuracy.

## Evidence index

- `README.md`: ownership, app origin, integration behavior and documented DS repository.
- `backend/README.md`: reproducibility, algorithm, results and limitations.
- `backend/QA_REPORT.md`: dated verification history; later checkpoints supersede earlier pending/failing statements.
- `backend/ds_pipeline.py`, `backend/ds_routes.py`, `backend/macro.py`: DS implementation.
- `backend/train_models.py`, `backend/model_evaluation.py`, `backend/evaluate_independent.py`: AI training/evaluation.
- `backend/artifacts/`: saved metrics, model/policy, QA output and charts.
- `lib/`: app integration; `test/`: Flutter regression coverage.

This checklist is a local code/documentation review. It does not verify remote
repository status, fork metadata, externally stored reports/videos or coordination
that took place outside this repository.
