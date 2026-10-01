import hashlib
import json
from pathlib import Path
from typing import Any

import numpy as np
from sklearn.metrics import (
    accuracy_score,
    confusion_matrix,
    f1_score,
    precision_recall_fscore_support,
)

LABELS = ["emergency", "urgent", "routine", "self_care", "insufficient"]


def load_dataset() -> tuple[list[str], np.ndarray]:
    path = (
        Path(__file__).resolve().parents[1]
        / "datasets"
        / "bengali_triage"
        / "examples.json"
    )
    data = json.loads(path.read_text(encoding="utf-8"))
    return [item["text"] for item in data], np.array(
        [item["label"] for item in data], dtype=str
    )


def compute_metrics(y_true: Any, y_pred: Any) -> dict[str, Any]:
    y_true = np.asarray(y_true)
    y_pred = np.asarray(y_pred)
    precision, recall, f1, support = precision_recall_fscore_support(
        y_true, y_pred, labels=LABELS, zero_division=0
    )
    emergency_mask = y_true == "emergency"
    emergency_n = int(emergency_mask.sum())
    emergency_missed = int(
        np.logical_and(emergency_mask, y_pred != "emergency").sum()
    )
    return {
        "accuracy": float(accuracy_score(y_true, y_pred)),
        "macro_f1": float(f1_score(
            y_true, y_pred, labels=LABELS, average="macro", zero_division=0
        )),
        "per_class": {
            label: {
                "precision": float(precision[index]),
                "recall": float(recall[index]),
                "f1": float(f1[index]),
                "support": int(support[index]),
            }
            for index, label in enumerate(LABELS)
        },
        "confusion_matrix": confusion_matrix(
            y_true, y_pred, labels=LABELS
        ).tolist(),
        "emergency_fnr": (
            float(emergency_missed / emergency_n) if emergency_n else 0.0
        ),
        "emergency_fn": emergency_missed,
        "emergency_n": emergency_n,
        "emergency_missed": emergency_missed,
        "emergency_recall_k": emergency_n - emergency_missed,
    }


def wilson_ci(k: int, n: int, z: float = 1.96) -> tuple[float, float]:
    if n == 0:
        return 0.0, 0.0
    proportion = k / n
    denominator = 1 + z**2 / n
    center = (proportion + z**2 / (2 * n)) / denominator
    margin = (
        z
        * np.sqrt(
            proportion * (1 - proportion) / n + z**2 / (4 * n**2)
        )
        / denominator
    )
    return max(0.0, float(center - margin)), min(1.0, float(center + margin))


def bootstrap_macro_f1_ci(
    y_true: Any,
    y_pred: Any,
    n: int = 1000,
    seed: int = 42,
) -> tuple[float, float]:
    y_true = np.asarray(y_true)
    y_pred = np.asarray(y_pred)
    rng = np.random.default_rng(seed)
    scores = []
    for _ in range(n):
        indices = rng.integers(0, len(y_true), len(y_true))
        scores.append(
            f1_score(
                y_true[indices],
                y_pred[indices],
                labels=LABELS,
                average="macro",
                zero_division=0,
            )
        )
    return float(np.percentile(scores, 2.5)), float(np.percentile(scores, 97.5))


def file_sha256(path: str | Path) -> str:
    digest = hashlib.sha256()
    with Path(path).open("rb") as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()
