"""PSA OpenSTAT 2023 FIES Table 7 data cleaning and budget-share benchmarking pipeline.

Covers all 138 Philippine geographic entities (PHILIPPINES, 17 regions, provinces,
and HUCs) across 41 Major Expenditure Group rows and 11 income decile indicators.
"""

from __future__ import annotations

from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path
import re
from typing import Dict, List, Optional, Tuple

import pandas as pd

DATA_PATH = Path(__file__).resolve().parent / "data" / "psa_fies_2023.csv"

REGION_COL = "Region, Province, and HUC"
GROUP_COL = "Major Expenditure Group"
TOTAL_ROW_LABEL = "Total Family Expenditure (in millions)"

DEFAULT_REGION = "PHILIPPINES"
DEFAULT_DECILE = "All Income Groups"

INCOME_COLUMNS: List[str] = [
    "All Income Groups",
    "1st Decile",
    "2nd Decile",
    "3rd Decile",
    "4th Decile",
    "5th Decile",
    "6th Decile",
    "7th Decile",
    "8th Decile",
    "9th Decile",
    "10th Decile",
]

# PSA OpenSTAT omits the leading ".." on "Fish and Other Seafood" even though it
# is a subcategory of "Food Consumed at Home".
UNPREFIXED_SUBCATEGORIES = {"Fish and Other Seafood"}

# PSA splits Ready Made Food across two row labels depending on region; coalesce them.
READY_MADE_FOOD_ALIASES = {
    "Ready Made Food and Other Food Not Elsewhere Classified",
    "Ready Made Food and Other Food nec",
}
READY_MADE_FOOD_CANONICAL = "Ready Made Food and Other Food nec"

# Partition of PSA FIES top-level Major Expenditure Groups into Keepr's 10 unified categories.
KEEPR_TO_PSA_GROUPS: Dict[str, List[str]] = {
    "Food": [
        "Food and Non-Alcoholic Beverages",
    ],
    "Utilities & Housing": [
        "Housing, Water, Electricity, Gas and Other Fuels",
    ],
    "Transport": [
        "Transport",
    ],
    "Communication": [
        "Information and Communication",
    ],
    "Health": [
        "Health",
    ],
    "Education": [
        "Education",
    ],
    "Shopping & Clothing": [
        "Clothing and Footwear",
        "Furnishings and Routine Household Maintenance",
        "Durable Furniture and Equipment",
    ],
    "Entertainment": [
        "Recreation, Sport and Culture",
        "Hotels (Accommodation Services)",
        "Alcoholic Beverages and Tobacco",
    ],
    "Personal Care": [
        "Personal care, social protection and miscellaneous goods and services",
    ],
    "Others": [
        "Other Expenditures",
        "Special Family Occasion",
        "Insurance and Financial Services",
        "Other Vegetable-Based Products",
        "Alcohol Production Services",
    ],
}

KEEPR_CATEGORIES: List[str] = list(KEEPR_TO_PSA_GROUPS.keys())

# Case-insensitive aliases including 3rd-year Keepr quick names & wallet icons.
KEEPR_CATEGORY_ALIASES: Dict[str, str] = {
    "food": "Food",
    "groceries": "Food",
    "grocery": "Food",
    "dining": "Food",
    "restaurant": "Food",
    "utilities & housing": "Utilities & Housing",
    "utilities": "Utilities & Housing",
    "ultilities": "Utilities & Housing",
    "housing": "Utilities & Housing",
    "home": "Utilities & Housing",
    "bills": "Utilities & Housing",
    "payment": "Utilities & Housing",
    "rent": "Utilities & Housing",
    "transport": "Transport",
    "transportation": "Transport",
    "travels": "Transport",
    "travel": "Transport",
    "commute": "Transport",
    "communication": "Communication",
    "internet": "Communication",
    "load": "Communication",
    "telecom": "Communication",
    "health": "Health",
    "medical": "Health",
    "pharmacy": "Health",
    "emergency": "Health",
    "education": "Education",
    "school": "Education",
    "books": "Education",
    "tuition": "Education",
    "shopping & clothing": "Shopping & Clothing",
    "shopping": "Shopping & Clothing",
    "clothing": "Shopping & Clothing",
    "entertainment": "Entertainment",
    "leisure": "Entertainment",
    "personal care": "Personal Care",
    "personal": "Personal Care",
    "pet": "Personal Care",
    "others": "Others",
    "other": "Others",
    "miscellaneous": "Others",
}

_TAG_REGEX = re.compile(r"^\s*\[([^\]]+)\]\s*")


@dataclass(frozen=True)
class PsaFiesData:
    """Cleaned PSA OpenSTAT 2023 FIES Table 7 tables."""

    raw: pd.DataFrame
    totals: pd.DataFrame
    major_groups: pd.DataFrame
    subcategories: pd.DataFrame
    locations: Tuple[str, ...]
    location_lookup: Dict[str, str]


def _normalize_whitespace(value: object) -> str:
    return re.sub(r"\s+", " ", str(value)).strip()


def _coalesce_ready_made_food(sub_df: pd.DataFrame) -> pd.DataFrame:
    """Merge PSA's split Ready Made Food subcategory rows per location."""
    mask = sub_df["group_clean"].isin(READY_MADE_FOOD_ALIASES)
    if not mask.any():
        return sub_df

    other = sub_df.loc[~mask].copy()
    rmf = sub_df.loc[mask].copy()
    rmf["group_clean"] = READY_MADE_FOOD_CANONICAL

    # First non-null value across the duplicate rows for each location.
    agg_map = {col: "first" for col in INCOME_COLUMNS}
    merged_rmf = (
        rmf.groupby([REGION_COL, "group_clean"], sort=False, as_index=False)
        .agg(agg_map)
    )
    merged_rmf[GROUP_COL] = f"..{READY_MADE_FOOD_CANONICAL}"
    merged_rmf["is_subcategory"] = True

    combined = pd.concat([other, merged_rmf], ignore_index=True)
    return combined


@lru_cache(maxsize=1)
def load_psa_fies(csv_path: Path = DATA_PATH) -> PsaFiesData:
    """Load and clean PSA OpenSTAT 2023 FIES Table 7 CSV (cp1252, skiprows=2)."""
    df = pd.read_csv(
        csv_path,
        skiprows=2,
        encoding="cp1252",
        na_values=[".."],
    )

    df.columns = [_normalize_whitespace(c) for c in df.columns]
    df[REGION_COL] = df[REGION_COL].map(_normalize_whitespace)
    df[GROUP_COL] = df[GROUP_COL].map(_normalize_whitespace)

    for col in INCOME_COLUMNS:
        df[col] = pd.to_numeric(df[col], errors="coerce")

    is_total = df[GROUP_COL] == TOTAL_ROW_LABEL
    is_sub = (~is_total) & (
        df[GROUP_COL].str.startswith("..")
        | df[GROUP_COL].isin(UNPREFIXED_SUBCATEGORIES)
    )

    df["is_total"] = is_total
    df["is_subcategory"] = is_sub
    df["group_clean"] = df[GROUP_COL].str.lstrip(".").str.strip()

    totals = (
        df.loc[is_total, [REGION_COL, *INCOME_COLUMNS]]
        .set_index(REGION_COL)
        .copy()
    )
    major_groups = df.loc[(~is_total) & (~is_sub)].copy().reset_index(drop=True)
    subcategories = _coalesce_ready_made_food(
        df.loc[is_sub].copy().reset_index(drop=True)
    )

    locations = tuple(dict.fromkeys(df[REGION_COL].tolist()))
    location_lookup = {loc.casefold(): loc for loc in locations}

    return PsaFiesData(
        raw=df,
        totals=totals,
        major_groups=major_groups,
        subcategories=subcategories,
        locations=locations,
        location_lookup=location_lookup,
    )


def list_locations() -> List[str]:
    """Return all 138 available PSA FIES 2023 locations."""
    return list(load_psa_fies().locations)


def resolve_location(region: Optional[str] = None) -> str:
    """Resolve a case-insensitive location name, defaulting to PHILIPPINES."""
    data = load_psa_fies()
    if not region or not region.strip():
        return DEFAULT_REGION
    key = _normalize_whitespace(region).casefold()
    if key in data.location_lookup:
        return data.location_lookup[key]
    raise ValueError(
        f"Unknown PSA FIES location '{region}'. "
        f"Use list_locations() to see all {len(data.locations)} supported locations."
    )


def resolve_decile(decile: Optional[str] = None) -> str:
    """Resolve a case-insensitive income decile column name."""
    if not decile or not decile.strip():
        return DEFAULT_DECILE
    lookup = {col.casefold(): col for col in INCOME_COLUMNS}
    key = _normalize_whitespace(decile).casefold()
    if key in lookup:
        return lookup[key]
    raise ValueError(
        f"Unknown income decile '{decile}'. "
        f"Supported values: {', '.join(INCOME_COLUMNS)}."
    )


def compute_implied_millions(total_millions: float, share_pct: float) -> float:
    """Convert a PSA percentage budget share into implied expenditure (in million PHP)."""
    return round(float(total_millions) * (float(share_pct) / 100.0), 2)


def compute_user_share_pct(category_spend: float, total_expense: float) -> float:
    """Compute a Keepr user's category share (% of total expense)."""
    if total_expense <= 0:
        return 0.0
    return round((float(category_spend) / float(total_expense)) * 100.0, 2)


def map_keepr_category(label: Optional[str]) -> str:
    """Normalize a category tag or Keepr quick-name into one of the 10 unified categories."""
    if not label or not label.strip():
        return "Others"
    cleaned = _normalize_whitespace(label).casefold()
    if cleaned in KEEPR_CATEGORY_ALIASES:
        return KEEPR_CATEGORY_ALIASES[cleaned]
    for canonical in KEEPR_CATEGORIES:
        if canonical.casefold() == cleaned:
            return canonical
    return "Others"


def extract_category_from_name(name: str) -> str:
    """Extract [Category] prefix from a Keepr transaction name, or match built-in quick names."""
    match = _TAG_REGEX.match(name or "")
    if match:
        return map_keepr_category(match.group(1))
    return map_keepr_category(name)


def get_region_benchmarks(
    region: Optional[str] = DEFAULT_REGION,
    decile: Optional[str] = DEFAULT_DECILE,
) -> Dict[str, object]:
    """Return cleaned PSA FIES 2023 total expenditure and budget shares for a location & decile."""
    data = load_psa_fies()
    resolved_region = resolve_location(region)
    resolved_decile = resolve_decile(decile)

    total_millions = float(data.totals.loc[resolved_region, resolved_decile])

    region_major = data.major_groups.loc[
        data.major_groups[REGION_COL] == resolved_region
    ]
    major_group_shares: Dict[str, float] = {}
    major_group_millions: Dict[str, float] = {}

    for _, row in region_major.iterrows():
        grp = str(row["group_clean"])
        val = row[resolved_decile]
        share = 0.0 if pd.isna(val) else round(float(val), 2)
        major_group_shares[grp] = share
        major_group_millions[grp] = compute_implied_millions(total_millions, share)

    keepr_benchmarks: Dict[str, float] = {}
    for keepr_cat, psa_groups in KEEPR_TO_PSA_GROUPS.items():
        cat_share = sum(major_group_shares.get(g, 0.0) for g in psa_groups)
        keepr_benchmarks[keepr_cat] = round(cat_share, 2)

    return {
        "region": resolved_region,
        "decile": resolved_decile,
        "total_expenditure_millions": round(total_millions, 2),
        "major_group_sum_pct": round(sum(major_group_shares.values()), 2),
        "major_group_shares": major_group_shares,
        "major_group_millions": major_group_millions,
        "keepr_category_benchmarks": keepr_benchmarks,
    }


def _verify_pipeline() -> None:
    """Run Issue #2 acceptance checks on psa_fies_2023.csv."""
    data = load_psa_fies()
    assert len(data.locations) == 138, f"Expected 138 locations, got {len(data.locations)}"
    assert "City of Las Piñas" in data.locations
    assert "City of Parañaque" in data.locations

    # Verify top-level major groups sum to ~100% across all 138 locations for All Income Groups.
    sums = (
        data.major_groups.groupby(REGION_COL)[DEFAULT_DECILE]
        .sum()
    )
    min_sum, max_sum = float(sums.min()), float(sums.max())
    assert 98.5 <= min_sum and max_sum <= 101.5, (
        f"Major group share sums out of range: [{min_sum:.2f}, {max_sum:.2f}]"
    )

    # Verify default PHILIPPINES benchmark and Keepr category mapping.
    ph = get_region_benchmarks()
    assert ph["region"] == "PHILIPPINES"
    assert ph["decile"] == "All Income Groups"
    assert set(ph["keepr_category_benchmarks"].keys()) == set(KEEPR_CATEGORIES)
    assert extract_category_from_name("[Food] Jollibee") == "Food"
    assert extract_category_from_name("Groceries") == "Food"
    assert extract_category_from_name("Travels") == "Transport"

    print(f"PSA FIES 2023 loaded cleanly: {len(data.raw)} rows, {len(data.locations)} locations")
    print(f"Major group share sum range (All Income Groups): {min_sum:.2f}% .. {max_sum:.2f}%")
    print(f"Default benchmark ({ph['region']} / {ph['decile']}):")
    print(f"  Total Family Expenditure: PHP {ph['total_expenditure_millions']:,.2f}M")
    for cat, pct in sorted(ph["keepr_category_benchmarks"].items(), key=lambda x: -x[1]):
        print(f"  - {cat:22s}: {pct:5.2f}%")


if __name__ == "__main__":
    _verify_pipeline()
