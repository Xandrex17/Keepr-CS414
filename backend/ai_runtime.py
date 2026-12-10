"""Shared inference normalization and personal-history anomaly rules."""
from __future__ import annotations

import re
import pandas as pd

DIRECTION = re.compile(r"^\s*\[(debit|credit)\]\s*", re.I)


def normalize_description(value: str) -> str:
    """Drop bank direction and normalize case/spacing without adding context."""
    return " ".join(DIRECTION.sub("", value).casefold().split())


def _iqr_stats(values: list[float]) -> dict[str, float]:
    series = pd.Series(values, dtype=float).dropna()
    if series.empty:
        return dict(q1=0.0, q3=0.0, iqr=0.0, median=0.0, upper_fence=0.0)
    q1, q3 = float(series.quantile(0.25)), float(series.quantile(0.75))
    iqr = max(0.0, q3 - q1)
    return {"q1": round(q1, 2), "q3": round(q3, 2), "iqr": round(iqr, 2),
            "median": round(float(series.median()), 2),
            "upper_fence": round(q3 + 1.5 * iqr if iqr > 0 else q3 * 1.5, 2)}


def check_personal_anomaly(category: str, amount_php: float, history_amounts: list[float], *,
                           allowance_php: float | None = None, min_history: int = 5) -> tuple[bool, str | None]:
    """Amounts must be validated, same-category PHP expenses preceding this one."""
    if allowance_php is not None and allowance_php > 0 and amount_php > allowance_php:
        return True, f"Amount ₱{amount_php:,.2f} exceeds your ₱{allowance_php:,.2f} allowance."
    valid = [float(v) for v in history_amounts if v is not None and float(v) >= 0]
    if len(valid) < min_history:
        return False, None
    upper_fence = _iqr_stats(valid)["upper_fence"]
    if upper_fence > 0 and amount_php > upper_fence:
        return True, f"Amount ₱{amount_php:,.2f} is above your usual {category} upper range (₱{upper_fence:,.2f})."
    return False, None
