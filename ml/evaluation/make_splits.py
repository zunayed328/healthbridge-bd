import json
from collections import Counter
from pathlib import Path

import numpy as np
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.metrics.pairwise import cosine_similarity
from sklearn.model_selection import StratifiedGroupKFold

from eval_utils import file_sha256, load_dataset

SEED = 42
N_SPLITS = 5
THRESHOLD = 0.8


def build_groups(texts: list[str]) -> list[int]:
    matrix = cosine_similarity(
        TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 4)).fit_transform(texts)
    )
    parent = list(range(len(texts)))

    def find(value: int) -> int:
        while parent[value] != value:
            parent[value] = parent[parent[value]]
            value = parent[value]
        return value

    def union(left: int, right: int) -> None:
        left_root, right_root = find(left), find(right)
        if left_root != right_root:
            parent[right_root] = left_root

    for left in range(len(texts)):
        for right in range(left + 1, len(texts)):
            if matrix[left, right] > THRESHOLD:
                union(left, right)

    roots = {root: index for index, root in enumerate(sorted({find(i) for i in parent}))}
    return [roots[find(index)] for index in range(len(texts))]


def main() -> None:
    texts, labels = load_dataset()
    groups = build_groups(texts)
    splitter = StratifiedGroupKFold(
        n_splits=N_SPLITS, shuffle=True, random_state=SEED
    )
    folds = []
    test_seen = []
    group_count = len(set(groups))
    largest_group = max(Counter(groups).values())
    if largest_group > len(texts) * 0.3:
        raise RuntimeError(
            f"Largest near-duplicate group has {largest_group} of {len(texts)} examples."
        )
    for fold_number, (train, test) in enumerate(
        splitter.split(texts, labels, groups), start=1
    ):
        train = train.tolist()
        test = test.tolist()
        assert set(train).isdisjoint(test)
        assert len(set(groups[index] for index in train) & set(groups[index] for index in test)) == 0
        folds.append({"fold": fold_number, "train_indices": train, "test_indices": test})
        test_seen.extend(test)
        emergency_count = sum(labels[index] == "emergency" for index in test)
        if emergency_count == 0:
            raise RuntimeError(f"fold {fold_number} has zero emergency test cases")
        print(
            f"fold {fold_number}: train={len(train)} test={len(test)} "
            f"test_emergency={emergency_count}"
        )

    assert sorted(test_seen) == list(range(len(texts)))
    assert len(test_seen) == len(set(test_seen))
    payload = {
        "dataset_sha256": file_sha256(
            Path(__file__).resolve().parents[1]
            / "datasets"
            / "bengali_triage"
            / "examples.json"
        ),
        "n_examples": len(texts),
        "seed": SEED,
        "similarity_threshold": THRESHOLD,
        "n_groups": len(set(groups)),
        "folds": folds,
    }
    output = (
        Path(__file__).resolve().parents[1]
        / "datasets"
        / "bengali_triage"
        / "splits_v2.json"
    )
    output.write_text(json.dumps(payload, indent=2), encoding="utf-8")
    print(f"groups: {payload['n_groups']}")
    print(f"largest_group: {largest_group}")
    print(f"saved: {output}")


if __name__ == "__main__":
    main()
