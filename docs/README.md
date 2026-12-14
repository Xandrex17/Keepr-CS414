# Keepr documentation

The [main README](../README.md) explains the current AI implementation, evaluation limits, API, and local setup.

## Current technical references

| Document | Purpose |
| --- | --- |
| [Backend README](../backend/README.md) | Backend setup, tests, and artifact responsibilities |
| [Smart Tag contract](../backend/SMART_TAG.md) | API and mobile presentation requirements |
| [Deployment setup](../backend/RENDER_SETUP.md) | Render configuration and preflight |
| [QA report](../backend/QA_REPORT.md) | Dated verification history and remaining checks |

## Project planning and handover

| Document | Purpose |
| --- | --- |
| [Project context](project/Context.md) | Original integration context and constraints |
| [Product requirements](project/PRD.md) | Planned requirements and acceptance criteria |
| [Issue backlog](project/ISSUES.md) | Implementation tasks and recorded checkpoints |
| [Technical handoff](project/HANDOFF.md) | Historical implementation review and remaining work |
| [AI improvement handoff](project/AI_IMPROVEMENT_HANDOFF.md) | Proposed independent evaluation and model-improvement work |
| [Submission checklist](project/PROJECT_SUBMISSION_CHECKLIST.md) | Submission evidence and unresolved requirements |
| [Original project usage terms](project/BASELINE_TERMS.md) | Preserved base-application usage statement |

Planning and handover files were relocated from the repository root during cleanup. Their original dates, proposals, and evidence labels are retained. Commands and source paths in historical prose generally assume execution from the repository root, even though the documents now live here. When checkpoints disagree, inspect the current source and the latest relevant QA entry.

## Local cleanup archive

Reference templates, conversation notes, logs, browser snapshots, an unused legacy model export, and the empty `web_entrypoint.dart` were moved to `.cleanup-archive/workspace-cleanup-2026-12-14/`. The archive is ignored by Git and is not a project dependency.

Its `manifest.json` records every move and original file hashes. Files can be recovered locally from their recorded destinations. No source platform, current classifier/policy, training dataset, test suite, or evaluation evidence was removed.
