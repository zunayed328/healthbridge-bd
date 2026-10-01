import json
import platform
import sys
from collections import Counter
from pathlib import Path

import numpy as np
import scipy
import sklearn
from scipy import sparse
from sklearn.feature_extraction.text import HashingVectorizer, TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import Pipeline

from eval_utils import (
    LABELS,
    bootstrap_macro_f1_ci,
    compute_metrics,
    file_sha256,
    load_dataset,
    wilson_ci,
)

SEED = 42
ROUNDS = 30
LOCAL_STEPS = 5
L2_LAMBDA = 1e-3
LEARNING_RATE = 0.5
N_NODES = 3

ROOT = Path(__file__).resolve().parents[2]
DATASET = ROOT / "ml" / "datasets" / "bengali_triage" / "examples.json"
SPLITS = ROOT / "ml" / "ml" / "datasets" / "bengali_triage" / "splits_v2.json"
if not SPLITS.exists():
    SPLITS = ROOT / "ml" / "datasets" / "bengali_triage" / "splits_v2.json"
OUTPUT = ROOT / "ml" / "evaluation" / "eval_v2_classical.json"


def softmax_predict(weights, bias, features):
    logits = features @ weights.T + bias
    logits -= logits.max(axis=1, keepdims=True)
    probabilities = np.exp(logits)
    probabilities /= probabilities.sum(axis=1, keepdims=True)
    return np.array(LABELS)[probabilities.argmax(axis=1)]


def train_softmax(features, labels, steps, initial=None):
    weights = (
        np.zeros((len(LABELS), features.shape[1]), dtype=np.float64)
        if initial is None
        else initial[0].copy()
    )
    bias = (
        np.zeros(len(LABELS), dtype=np.float64)
        if initial is None
        else initial[1].copy()
    )
    encoded = np.zeros((len(labels), len(LABELS)))
    for row, label in enumerate(labels):
        encoded[row, LABELS.index(label)] = 1.0
    for _ in range(steps):
        logits = features @ weights.T + bias
        logits -= logits.max(axis=1, keepdims=True)
        probabilities = np.exp(logits)
        probabilities /= probabilities.sum(axis=1, keepdims=True)
        error = probabilities - encoded
        gradient_weights = (error.T @ features) / len(labels) + L2_LAMBDA * weights
        gradient_bias = error.mean(axis=0)
        weights -= LEARNING_RATE * gradient_weights
        bias -= LEARNING_RATE * gradient_bias
    return weights, bias


def majority_label(labels):
    counts = Counter(labels)
    return sorted(counts, key=lambda label: (-counts[label], LABELS.index(label)))[0]


def rules_only_predict(texts):
    predictions = []
    for text in texts:
        normalized = text.lower()
        emergency = (
            (
                ("বুকে" in normalized or "বুক" in normalized or "chest" in normalized)
                and any(
                    term in normalized
                    for term in (
                        "শ্বাস",
                        "শ্বাসকষ্ট",
                        "শ্বাস নিতে কষ্ট",
                        "breath",
                        "dyspnea",
                    )
                )
            )
            or any(
                term in normalized
                for term in (
                    "অজ্ঞান",
                    "শ্বাস নিচ্ছে না",
                    "শ্বাস বন্ধ",
                    "খিঁচুনি",
                    "বিদ্যুৎ স্পর্শ",
                    "ডুবে",
                    "not breathing",
                    "unconscious",
                    "seizure",
                    "রক্ত পড়ছে",
                    "রক্তক্ষরণ",
                    "মুখ বেঁকে",
                    "হাত পা অবশ",
                    "stroke",
                    "severe bleeding",
                )
            )
        )
        predictions.append("emergency" if emergency else "insufficient")
    return np.array(predictions)


def make_nodes(train_indices, labels, attempt):
    rng = np.random.default_rng(SEED + attempt)
    assignments = {node: [] for node in range(N_NODES)}
    for label in LABELS:
        indices = [index for index in train_indices if labels[index] == label]
        probabilities = rng.dirichlet(np.full(N_NODES, 0.5))
        for index in indices:
            assignments[int(rng.choice(N_NODES, p=probabilities))].append(index)
    sizes = [len(indices) for indices in assignments.values()]
    if min(sizes) < 10:
        return None
    flat = [index for values in assignments.values() for index in values]
    assert len(flat) == len(set(flat)) == len(train_indices)
    assert set(flat) == set(train_indices)
    return assignments


def pooled_result(y_true, predictions, fold_scores):
    metrics = compute_metrics(y_true, predictions)
    metrics["macro_f1_ci_95"] = list(bootstrap_macro_f1_ci(y_true, predictions))
    low, high = wilson_ci(metrics["emergency_missed"], metrics["emergency_n"])
    metrics["emergency_fnr_ci_95"] = [low, high]
    metrics["emergency_fnr_k_n"] = (
        metrics["emergency_missed"],
        metrics["emergency_n"],
    )
    metrics["per_fold_macro_f1_mean"] = float(np.mean(fold_scores))
    metrics["per_fold_macro_f1_std"] = float(np.std(fold_scores))
    return metrics


def main():
    texts, labels = load_dataset()
    expected_hash = json.loads(SPLITS.read_text(encoding="utf-8"))["dataset_sha256"]
    actual_hash = file_sha256(DATASET)
    if expected_hash != actual_hash:
        raise RuntimeError("Dataset SHA-256 does not match splits_v2.json")
    split_data = json.loads(SPLITS.read_text(encoding="utf-8"))
    folds = split_data["folds"]

    predictions = {
        "majority": np.empty(len(labels), dtype=object),
        "tfidf_logistic": np.empty(len(labels), dtype=object),
        "fedavg": np.empty(len(labels), dtype=object),
        "centralized": np.empty(len(labels), dtype=object),
        "local_only_majority": np.empty(len(labels), dtype=object),
    }
    fold_scores = {name: [] for name in predictions}
    local_node_scores = []
    local_node_ranges = []
    node_distributions = []
    fedavg_curves = []

    for fold in folds:
        train_indices = fold["train_indices"]
        test_indices = fold["test_indices"]
        train_texts = [texts[index] for index in train_indices]
        train_labels = labels[train_indices]
        test_texts = [texts[index] for index in test_indices]

        majority = majority_label(train_labels)
        majority_predictions = np.array([majority] * len(test_indices))
        predictions["majority"][test_indices] = majority_predictions
        fold_scores["majority"].append(
            compute_metrics(labels[test_indices], majority_predictions)["macro_f1"]
        )

        pipeline = Pipeline(
            [
                ("tfidf", TfidfVectorizer(
                    analyzer="char_wb", ngram_range=(2, 4), sublinear_tf=True
                )),
                ("classifier", LogisticRegression(
                    max_iter=1000, random_state=SEED
                )),
            ]
        )
        pipeline.fit(train_texts, train_labels)
        tfidf_predictions = pipeline.predict(test_texts)
        predictions["tfidf_logistic"][test_indices] = tfidf_predictions
        fold_scores["tfidf_logistic"].append(
            compute_metrics(labels[test_indices], tfidf_predictions)["macro_f1"]
        )

        hash_vectorizer = HashingVectorizer(
            analyzer="char_wb",
            ngram_range=(2, 4),
            n_features=2**13,
            alternate_sign=False,
            norm="l2",
        )
        train_features = hash_vectorizer.transform(train_texts).tocsr()
        test_features = hash_vectorizer.transform(test_texts).tocsr()
        assignments = None
        attempt = 0
        while assignments is None:
            assignments = make_nodes(train_indices, labels, attempt)
            attempt += 1
        node_distributions.append({
            str(fold["fold"]): {
                chr(65 + node): dict(Counter(labels[index] for index in indices))
                for node, indices in assignments.items()
            }
        })

        local_predictions = []
        node_scores = {}
        for node, node_indices in assignments.items():
            positions = [train_indices.index(index) for index in node_indices]
            local_weights = train_softmax(
                train_features[positions],
                labels[node_indices],
                ROUNDS * LOCAL_STEPS,
            )
            node_prediction = softmax_predict(
                local_weights[0], local_weights[1], test_features
            )
            local_predictions.append(node_prediction)
            node_scores[chr(65 + node)] = compute_metrics(
                labels[test_indices], node_prediction
            )["macro_f1"]
        local_node_scores.append({"fold": fold["fold"], "macro_f1": node_scores})
        local_node_ranges.append({
            "fold": fold["fold"],
            "mean_macro_f1": float(np.mean(list(node_scores.values()))),
            "min_macro_f1": float(np.min(list(node_scores.values()))),
            "max_macro_f1": float(np.max(list(node_scores.values()))),
        })
        local_matrix = np.array(local_predictions)
        local_vote = np.array([
            majority_label(local_matrix[:, column])
            for column in range(local_matrix.shape[1])
        ])
        predictions["local_only_majority"][test_indices] = local_vote
        fold_scores["local_only_majority"].append(
            compute_metrics(labels[test_indices], local_vote)["macro_f1"]
        )

        centralized = train_softmax(
            train_features, train_labels, ROUNDS * LOCAL_STEPS
        )
        centralized_predictions = softmax_predict(
            centralized[0], centralized[1], test_features
        )
        predictions["centralized"][test_indices] = centralized_predictions
        fold_scores["centralized"].append(
            compute_metrics(
                labels[test_indices], centralized_predictions
            )["macro_f1"]
        )

        global_weights = np.zeros((len(LABELS), train_features.shape[1]))
        global_bias = np.zeros(len(LABELS))
        curve = []
        for round_number in range(1, ROUNDS + 1):
            local_models = []
            total = len(train_indices)
            for node, node_indices in assignments.items():
                positions = [train_indices.index(index) for index in node_indices]
                model = train_softmax(
                    train_features[positions],
                    labels[node_indices],
                    LOCAL_STEPS,
                    initial=(global_weights, global_bias),
                )
                local_models.append((model, len(node_indices)))
            global_weights = sum(
                model[0] * count / total for model, count in local_models
            )
            global_bias = sum(
                model[1] * count / total for model, count in local_models
            )
            round_predictions = softmax_predict(
                global_weights, global_bias, test_features
            )
            curve.append({
                "round": round_number,
                "macro_f1": compute_metrics(
                    labels[test_indices], round_predictions
                )["macro_f1"],
            })
        fedavg_curves.append({"fold": fold["fold"], "rounds": curve})
        fedavg_predictions = softmax_predict(
            global_weights, global_bias, test_features
        )
        predictions["fedavg"][test_indices] = fedavg_predictions
        fold_scores["fedavg"].append(
            compute_metrics(
                labels[test_indices], fedavg_predictions
            )["macro_f1"]
        )

    model_results = {
        name: pooled_result(labels, prediction, fold_scores[name])
        for name, prediction in predictions.items()
    }
    rules_predictions = np.empty(len(labels), dtype=object)
    rules_fold_scores = []
    for fold in folds:
        test_indices = fold["test_indices"]
        fold_predictions = rules_only_predict([texts[index] for index in test_indices])
        rules_predictions[test_indices] = fold_predictions
        rules_fold_scores.append(
            compute_metrics(labels[test_indices], fold_predictions)["macro_f1"]
        )
    model_results["rules_only"] = pooled_result(
        labels, rules_predictions, rules_fold_scores
    )
    print("Rules-only baseline: copied emergency rules from triage_service.py; no urgent rules exist.")
    print("model | accuracy | macro-F1 (95% CI) | emergency recall k/n | FNR (95% CI)")
    for name, result in model_results.items():
        print(
            f"{name} | {result['accuracy']:.4f} | "
            f"{result['macro_f1']:.4f} "
            f"({result['macro_f1_ci_95'][0]:.4f}, {result['macro_f1_ci_95'][1]:.4f}) | "
            f"{result['emergency_recall_k']}/{result['emergency_n']} | "
            f"{result['emergency_fnr']:.4f} "
            f"({result['emergency_fnr_ci_95'][0]:.4f}, {result['emergency_fnr_ci_95'][1]:.4f})"
        )
    curve_values = [
        point["macro_f1"]
        for fold in fedavg_curves
        for point in fold["rounds"]
    ]
    round_one = np.mean([fold["rounds"][0]["macro_f1"] for fold in fedavg_curves])
    round_thirty = np.mean([fold["rounds"][-1]["macro_f1"] for fold in fedavg_curves])
    print(
        f"FedAvg macro-F1 across rounds: min={min(curve_values):.4f}, "
        f"max={max(curve_values):.4f}, round1_mean={round_one:.4f}, "
        f"round30_mean={round_thirty:.4f}"
    )

    payload = {
        "dataset_sha256": actual_hash,
        "seed": SEED,
        "n_examples": len(labels),
        "models": model_results,
        "rules_only": {
            "status": "implemented",
            "source": "Copied emergency rule logic from triage_service.py; no urgent rules exist.",
        },
        "local_node_scores": local_node_scores,
        "local_node_ranges": local_node_ranges,
        "node_label_distributions": node_distributions,
        "fedavg_convergence": fedavg_curves,
        "library_versions": {
            "python": platform.python_version(),
            "numpy": np.__version__,
            "scipy": scipy.__version__,
            "scikit_learn": sklearn.__version__,
        },
        "hyperparameters": {
            "tfidf": {"analyzer": "char_wb", "ngram_range": [2, 4], "sublinear_tf": True},
            "hashing": {
                "n_features": 2**13,
                "alternate_sign": False,
                "norm": "l2",
                "ngram_range": [2, 4],
            },
            "rounds": ROUNDS,
            "local_steps": LOCAL_STEPS,
            "learning_rate": LEARNING_RATE,
            "l2_lambda": L2_LAMBDA,
            "dirichlet_alpha": 0.5,
            "nodes": N_NODES,
        },
        "limitations": [
            "Dataset contains 100 synthetic Bengali examples.",
            "Federated nodes are local simulations, not real institutions.",
            "Local-only pooled metrics use majority vote across simulated node models.",
            "No differential privacy or secure aggregation is implemented.",
            "Rules-only baseline copies emergency rule logic; the service exposes no urgent rules.",
        ],
    }
    OUTPUT.write_text(json.dumps(payload, indent=2), encoding="utf-8")
    print(f"saved: {OUTPUT}")


if __name__ == "__main__":
    main()
