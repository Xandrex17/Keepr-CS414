"""Shared abstention helpers for evaluation and the future prediction endpoint."""

import re

import numpy as np

# Payment method, marketplace or timing alone does not identify a spending
# purpose. Keep purpose words (food, fare, medicine, fees, clothes, etc.).
GENERIC_TRANSACTION_WORDS = frozenset("""
    a an the this that my our for to from of at in on by with and or is was
    sa ng mga ang kay ni ko namin para gamit gamitng via using through
    payment payments paid pay paying purchase purchases purchased buy buying
    bought bili binili bayad binayaran pambayad shopping transaction transactions
    receipt receipts expense expenses spending spent amount total cost order
    ordered received checkout successful online app something misc miscellaneous
    gcash maya paypal bank card debit credit cash money transfer transfers
    send sent out account wallet mall sm robinsons shopee lazada
    friend kasama ate kuya someone yesterday today morning evening weekly monthly
    week month yesterday nakalimutang bill service
""".split())


def has_category_evidence(description: str) -> bool:
    tokens = re.findall(r"\b[^\W\d_]{2,}\b", description.casefold())
    return any(token not in GENERIC_TRANSACTION_WORDS for token in tokens)


def effective_confidence(descriptions, confidence, policy):
    scores = np.asarray(confidence, dtype=float).copy()
    if policy.get("requires_category_evidence"):
        scores[~np.asarray([has_category_evidence(text) for text in descriptions])] = 0.0
    return scores
