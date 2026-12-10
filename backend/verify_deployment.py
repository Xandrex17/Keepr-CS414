"""Render build preflight. Validate prepared artifacts; never fit or download data."""
from __future__ import annotations

from importlib.metadata import version
import json
from pathlib import Path
import sys


def verify():
    if sys.version_info[:2] != (3, 12):
        raise RuntimeError("Use Python 3.12 to match the prepared classifier runtime")
    root = Path(__file__).resolve().parent
    # Every version in the minimal Linux runtime closure is pinned. Check local
    # installed versions as well as what pip would install on a fresh service.
    for line in (root / "requirements-runtime.txt").read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            package, expected = line.split("==", 1)
            if version(package) != expected:
                raise RuntimeError(f"Runtime mismatch for {package}: expected {expected}, got {version(package)}")
    if __package__:
        from . import main
    else:
        import main
    main.load_artifacts()
    try:
        health = main.health()
        assert health["model_loaded"]
        from_model = main.predict(main.PredictRequest(name="Jollibee chickenjoy", amount=150))
        if health["deployment_enabled"]:
            assert from_model.action == "suggest" and from_model.category == "Food"
            assert from_model.requires_confirmation
        manual = main.predict(main.PredictRequest(name="Jollibee chickenjoy", amount=150, selected_category="Transport"))
        assert manual.action == "manual" and manual.category == "Transport"
        ambiguous = main.predict(main.PredictRequest(name="GCash payment", amount=150))
        assert ambiguous.action == "choose_category"
        locations = main.ds_router.routes  # Router import must succeed from backend/.
        assert len(locations) == 5
        if "backend.train_models" in sys.modules or "train_models" in sys.modules:
            raise RuntimeError("Deployment must not import the training script")
        return {"status": "passed", "python": sys.version.split()[0],
                "sklearn": version("scikit-learn"), "classifier_sha256": main._sha256_file(main.CLASSIFIER_PATH),
                "release_stage": health["release_stage"], "validated_deployment_enabled": health["validated_deployment_enabled"],
                "training_executed": False}
    finally:
        main._state.update(classifier=None, policy=None, model_loaded=False)


if __name__ == "__main__":
    print(json.dumps(verify(), indent=2))
