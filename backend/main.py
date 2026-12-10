"""Unified FastAPI application for Keepr (AI + Data Science endpoints).

Run from repo root:
    python -m uvicorn backend.main:app --host 0.0.0.0 --port 8000

Run from backend/ (Render):
    uvicorn main:app --host 0.0.0.0 --port $PORT --workers 1
"""

from __future__ import annotations

import hashlib
import json
import math
import platform
import re
import warnings
from importlib.metadata import version
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Annotated, Any, Literal, Optional

import joblib
from sklearn.exceptions import InconsistentVersionWarning
from fastapi import FastAPI, HTTPException
from fastapi.encoders import jsonable_encoder
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field, field_validator

try:
    from ds_routes import router as ds_router
    from prediction_policy import effective_confidence
    from ds_pipeline import KEEPR_CATEGORIES
    from ai_runtime import check_personal_anomaly, normalize_description
except ImportError:
    from backend.ds_routes import router as ds_router  # type: ignore[no-redef]
    from backend.prediction_policy import effective_confidence  # type: ignore[no-redef]
    from backend.ds_pipeline import KEEPR_CATEGORIES
    from backend.ai_runtime import check_personal_anomaly, normalize_description

BACKEND_DIR = Path(__file__).resolve().parent
ARTIFACTS_DIR = BACKEND_DIR / "artifacts"
CLASSIFIER_PATH = ARTIFACTS_DIR / "classifier.joblib"
POLICY_PATH = ARTIFACTS_DIR / "classification_policy.json"
RELEASE_PATH = BACKEND_DIR / "smart_tag_release.json"

_CATEGORY_PREFIX_RE = re.compile(r"^\s*\[[^\]]+\]\s*")

_state: dict[str, Any] = {
    "classifier": None,
    "policy": None,
    "model_loaded": False,
}


def _sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_artifacts() -> None:
    """Load the prepared classifier and classification policy once at startup."""
    if not POLICY_PATH.exists():
        raise FileNotFoundError(f"Missing classification policy: {POLICY_PATH}")
    if not CLASSIFIER_PATH.exists():
        raise FileNotFoundError(f"Missing classifier artifact: {CLASSIFIER_PATH}")

    policy = json.loads(POLICY_PATH.read_text(encoding="utf-8"))
    expected_sha = policy.get("classifier_sha256")
    actual_sha = _sha256_file(CLASSIFIER_PATH)
    if not expected_sha or actual_sha != expected_sha:
        raise RuntimeError(
            f"Classifier SHA256 mismatch: expected {expected_sha}, got {actual_sha}"
        )

    with warnings.catch_warnings():
        warnings.simplefilter("error", InconsistentVersionWarning)
        classifier = joblib.load(CLASSIFIER_PATH)
    if set(classifier.classes_) != set(KEEPR_CATEGORIES):
        raise RuntimeError("Classifier categories do not match the shared Keepr categories")
    threshold = policy.get("threshold")
    if policy.get("suggestions_enabled") and (
        not isinstance(threshold, (int, float)) or isinstance(threshold, bool)
        or not math.isfinite(threshold) or not 0 < threshold <= 1
    ):
        raise RuntimeError("Enabled suggestions require a finite threshold in (0, 1]")
    release = json.loads(RELEASE_PATH.read_text(encoding="utf-8"))
    smart_tag_enabled = release.get("enabled") is True
    if smart_tag_enabled and (release.get("stage") != "smart_tag" or release.get("requires_confirmation") is not True):
        raise RuntimeError("Smart Tag suggestions must require user confirmation")
    # Release approval is separate from measured validation results. Never change
    # the saved classifier policy to imply the model passed independent testing.
    runtime_policy = dict(policy)
    runtime_policy["validated_deployment_enabled"] = bool(policy.get("deployment_enabled", False))
    runtime_policy["deployment_enabled"] = smart_tag_enabled or runtime_policy["validated_deployment_enabled"]
    runtime_policy["release_stage"] = "smart_tag" if smart_tag_enabled else ("validated" if runtime_policy["deployment_enabled"] else "disabled")
    _state["classifier"] = classifier
    _state["policy"] = runtime_policy
    _state["model_loaded"] = True


@asynccontextmanager
async def lifespan(_app: FastAPI):
    load_artifacts()
    try:
        yield
    finally:
        _state["classifier"] = None
        _state["policy"] = None
        _state["model_loaded"] = False


app = FastAPI(
    title="Keepr API",
    version="1.0.0",
    description="Unified AI categorization and Data Science benchmarks API for Keepr.",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(ds_router)


@app.exception_handler(RequestValidationError)
async def validation_error(_request, exc: RequestValidationError):
    # Python's JSON parser accepts NaN/Infinity, but JSON responses cannot encode
    # them. Preserve field errors while rendering non-finite rejected inputs safely.
    def json_safe(value):
        if isinstance(value, float) and not math.isfinite(value):
            return str(value)
        if isinstance(value, dict):
            return {key: json_safe(item) for key, item in value.items()}
        if isinstance(value, list):
            return [json_safe(item) for item in value]
        return value

    return JSONResponse(status_code=422, content={"detail": json_safe(jsonable_encoder(exc.errors()))})


class PredictRequest(BaseModel):
    name: str = Field(..., min_length=1, max_length=120)
    amount: float = Field(..., ge=0.0)
    wallet_type: Literal["solo", "group"] = "solo"
    selected_category: Optional[str] = None
    history_amounts: Optional[list[Annotated[float, Field(ge=0, allow_inf_nan=False)]]] = Field(
        None, max_length=1000, description="Previous expense amounts in PHP for this same category; exclude this expense and income."
    )
    allowance_php: Optional[Annotated[float, Field(ge=0, allow_inf_nan=False)]] = None

    @field_validator("name")
    @classmethod
    def _clean_name(cls, value: str) -> str:
        stripped = _CATEGORY_PREFIX_RE.sub("", value).strip()
        if not stripped:
            raise ValueError("Transaction name must not be empty")
        return stripped

    @field_validator("amount")
    @classmethod
    def _finite_amount(cls, value: float) -> float:
        if not math.isfinite(value):
            raise ValueError("Amount must be finite")
        return float(value)

    @field_validator("selected_category")
    @classmethod
    def _valid_selected_category(cls, value: Optional[str]) -> Optional[str]:
        if value is None:
            return None
        cleaned = value.strip()
        if not cleaned:
            return None
        if cleaned not in KEEPR_CATEGORIES:
            raise ValueError(f"Unknown category: {cleaned}")
        return cleaned


class PredictResponse(BaseModel):
    category: Optional[str]
    action: Literal["suggest", "choose_category", "manual"]
    confidence: float
    is_anomaly: bool
    alert: Optional[str]
    deployment_enabled: bool
    anomaly_detection_enabled: bool = False
    release_stage: Literal["smart_tag", "validated", "disabled"] = "smart_tag"
    requires_confirmation: bool = False
    confidence_kind: Literal["model_score", "manual_choice"] = Field(
        "model_score", description="Informational model score, not a calibrated probability of correctness. Render as secondary text."
    )


@app.get("/health")
def health() -> dict[str, Any]:
    policy = _state.get("policy") or {}
    return {
        "status": "ok" if _state["model_loaded"] else "degraded",
        "model_loaded": bool(_state["model_loaded"]),
        "runtime": {"python": platform.python_version(), "scikit_learn": version("scikit-learn")},
        "classifier_sha256": policy.get("classifier_sha256"),
        "deployment_enabled": bool(policy.get("deployment_enabled", False)),
        "validated_deployment_enabled": bool(policy.get("validated_deployment_enabled", False)),
        "release_stage": policy.get("release_stage", "disabled"),
        "smart_tag_requires_confirmation": policy.get("release_stage") == "smart_tag",
        "anomaly_detection_enabled": False,
        "categories": list(KEEPR_CATEGORIES),
    }


@app.post("/api/ai/predict", response_model=PredictResponse)
def predict(payload: PredictRequest) -> PredictResponse:
    if not _state["model_loaded"] or _state["classifier"] is None or _state["policy"] is None:
        raise HTTPException(status_code=503, detail="AI model artifacts are not loaded")

    policy: dict[str, Any] = _state["policy"]
    deployment_enabled = bool(policy.get("deployment_enabled", False))

    # Explicit user choice always overrides AI.
    if payload.selected_category is not None:
        has_personal_ref = bool(payload.allowance_php and payload.allowance_php > 0) or len(payload.history_amounts or []) >= 5
        is_anomaly, alert = (
            check_personal_anomaly(
                payload.selected_category,
                payload.amount,
                payload.history_amounts or [],
                allowance_php=payload.allowance_php,
            )
            if has_personal_ref
            else (False, None)
        )
        return PredictResponse(
            category=payload.selected_category,
            action="manual",
            confidence=1.0,
            is_anomaly=is_anomaly,
            alert=alert,
            deployment_enabled=deployment_enabled,
            anomaly_detection_enabled=has_personal_ref,
            release_stage=policy.get("release_stage", "disabled"),
            confidence_kind="manual_choice",
        )

    # Smart Tag approval enables editable suggestions without claiming validation passed.
    if not deployment_enabled or not policy.get("suggestions_enabled", False):
        return PredictResponse(
            category=None,
            action="choose_category",
            confidence=0.0,
            is_anomaly=False,
            alert=None,
            deployment_enabled=deployment_enabled,
            release_stage=policy.get("release_stage", "disabled"),
        )

    normalized = normalize_description(payload.name)
    classifier = _state["classifier"]
    probs = classifier.predict_proba([normalized])[0]
    best_idx = int(probs.argmax())
    raw_confidence = float(probs[best_idx])
    eff_conf = float(effective_confidence([normalized], [raw_confidence], policy)[0])
    threshold = float(policy.get("threshold", 0.5))

    if eff_conf >= threshold:
        predicted_category = str(classifier.classes_[best_idx])
        has_personal_ref = bool(payload.allowance_php and payload.allowance_php > 0) or len(payload.history_amounts or []) >= 5
        is_anomaly, alert = (
            check_personal_anomaly(
                predicted_category,
                payload.amount,
                payload.history_amounts or [],
                allowance_php=payload.allowance_php,
            )
            if has_personal_ref
            else (False, None)
        )
        return PredictResponse(
            category=predicted_category,
            action="suggest",
            confidence=round(eff_conf, 4),
            is_anomaly=is_anomaly,
            alert=alert,
            deployment_enabled=True,
            anomaly_detection_enabled=has_personal_ref,
            release_stage=policy.get("release_stage", "disabled"),
            requires_confirmation=True,
        )

    return PredictResponse(
        category=None,
        action="choose_category",
        confidence=round(eff_conf, 4),
        is_anomaly=False,
        alert=None,
        deployment_enabled=True,
        release_stage=policy.get("release_stage", "disabled"),
    )
