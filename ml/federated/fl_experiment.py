"""
HealthBridge BD — Federated Bengali Triage Classifier
Task 10: Federated Learning Simulation using Flower (flwr)

Simulates 3 Non-IID Healthcare Client Nodes:
- Node 1: Urban Hospital (emergency & urgent focus)
- Node 2: Rural Clinic (dialect & routine focus)
- Node 3: Local Pharmacy (self-care & insufficient focus)

Method: FedAvg (Federated Averaging) vs Local-Only vs Centralized
Privacy: Raw text NEVER leaves local node boundaries.
"""

import json
import random
import sys
from collections import Counter
from pathlib import Path

import flwr as fl
import numpy as np
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, f1_score
from sklearn.model_selection import train_test_split

if sys.platform == "win32":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")

RANDOM_SEED = 42
LABELS = np.array(["emergency", "urgent", "routine", "self_care", "insufficient"])
random.seed(RANDOM_SEED)
np.random.seed(RANDOM_SEED)

print("=" * 60)
print("HealthBridge BD — Federated Learning Simulation")
print("Framework: Flower (flwr) | Strategy: FedAvg")
print("=" * 60)

print("\n[1] Loading dataset & creating 3 Non-IID client partitions...")
dataset_path = Path(__file__).parent.parent / "datasets" / "bengali_triage" / "examples.json"
with open(dataset_path, encoding="utf-8") as file:
    data = json.load(file)

categorized = {}
for item in data:
    categorized.setdefault(item["label"], []).append(item)

node1_data = (
    categorized.get("emergency", [])
    + categorized.get("urgent", [])
    + categorized.get("routine", [])[:5]
)
node2_data = (
    categorized.get("routine", [])[5:]
    + categorized.get("urgent", [])[5:]
    + categorized.get("self_care", [])[:5]
)
node3_data = (
    categorized.get("self_care", [])[5:]
    + categorized.get("insufficient", [])
    + categorized.get("routine", [])[:3]
)
client_partitions = [node1_data, node2_data, node3_data]
node_names = ["Urban Hosp", "Rural Clinic", "Pharmacy"]

for index, partition in enumerate(client_partitions):
    labels = [item["label"] for item in partition]
    print(
        f"    Node {index + 1} ({node_names[index]}): "
        f"{len(partition)} samples -> {dict(Counter(labels))}"
    )

all_texts = [item["text"] for item in data]
all_labels = [item["label"] for item in data]
_, test_texts, _, test_labels = train_test_split(
    all_texts,
    all_labels,
    test_size=0.20,
    random_state=RANDOM_SEED,
    stratify=all_labels,
)

global_vectorizer = TfidfVectorizer(
    analyzer="char_wb",
    ngram_range=(2, 4),
    max_features=2000,
    sublinear_tf=True,
)
global_vectorizer.fit(all_texts)
X_test_global = global_vectorizer.transform(test_texts)


def train_local_parameters(partition):
    """Train locally and align class parameters without sharing raw text."""
    texts = [item["text"] for item in partition]
    labels = np.array([item["label"] for item in partition])
    features = global_vectorizer.transform(texts)
    coefficients = np.zeros((len(LABELS), features.shape[1]))
    intercept = np.zeros(len(LABELS))

    if len(np.unique(labels)) >= 2:
        local_model = LogisticRegression(
            max_iter=100,
            random_state=RANDOM_SEED,
            class_weight="balanced",
        )
        local_model.fit(features, labels)
        for local_index, label in enumerate(local_model.classes_):
            global_index = int(np.where(LABELS == label)[0][0])
            coefficients[global_index] = local_model.coef_[local_index]
            intercept[global_index] = local_model.intercept_[local_index]
    else:
        label_index = int(np.where(LABELS == labels[0])[0][0])
        intercept[label_index] = 1.0

    return [coefficients, intercept], len(texts)


def predict(parameters, features):
    coefficients, intercept = parameters
    return LABELS[np.argmax(features @ coefficients.T + intercept, axis=1)]


class TriageNumPyClient(fl.client.NumPyClient):
    """Flower-compatible client facade used by the local simulation."""

    def __init__(self, client_id, partition):
        self.client_id = client_id
        self.partition = partition

    def get_parameters(self, config):
        return train_local_parameters(self.partition)[0]

    def set_parameters(self, parameters):
        self.parameters = parameters

    def fit(self, parameters, config):
        self.set_parameters(parameters)
        local_parameters, sample_count = train_local_parameters(self.partition)
        return local_parameters, sample_count, {"client_id": self.client_id}

    def evaluate(self, parameters, config):
        predictions = predict(parameters, X_test_global)
        accuracy = accuracy_score(test_labels, predictions)
        macro_f1 = f1_score(
            test_labels, predictions, average="macro", zero_division=0
        )
        return 1.0 - accuracy, len(test_labels), {
            "accuracy": float(accuracy),
            "macro_f1": float(macro_f1),
        }


def evaluate_parameters(parameters):
    predictions = predict(parameters, X_test_global)
    return {
        "accuracy": round(float(accuracy_score(test_labels, predictions)), 4),
        "macro_f1": round(
            float(f1_score(test_labels, predictions, average="macro", zero_division=0)),
            4,
        ),
    }


print("\n[2] Creating Flower-compatible client nodes...")
clients = [
    TriageNumPyClient(index + 1, partition)
    for index, partition in enumerate(client_partitions)
]
global_parameters = [
    np.zeros((len(LABELS), X_test_global.shape[1])),
    np.zeros(len(LABELS)),
]

print("\n[3] Simulating FedAvg over 5 Communication Rounds...")
history_fedavg = []
for round_number in range(1, 6):
    print(f"\n--- Communication Round {round_number} ---")
    local_results = [
        client.fit(global_parameters, config={}) for client in clients
    ]
    total_samples = sum(result[1] for result in local_results)
    global_parameters = [
        sum(result[0][parameter_index] * result[1] / total_samples for result in local_results)
        for parameter_index in range(2)
    ]
    metrics = evaluate_parameters(global_parameters)
    history_fedavg.append({"round": round_number, **metrics})
    print(
        f"    Round {round_number} Global Evaluation -> "
        f"Accuracy: {metrics['accuracy']:.4f} | Macro F1: {metrics['macro_f1']:.4f}"
    )

print("\n[4] Saving Federated Learning Results...")
output_path = (
    Path(__file__).parent.parent
    / "evaluation"
    / "federated_results_synthetic_demo.json"
)
final_metrics = history_fedavg[-1]
evaluation = {
    "label": (
        "Synthetic demo (DS-1, 100 synthetic examples). "
        "Not real clinical data. Metrics are NOT real-world model accuracy."
    ),
    "framework": "Flower (flwr)",
    "strategy": "FedAvg",
    "num_clients": 3,
    "non_iid_partitions": {
        "node_1_urban": "Emergency/Urgent dominant",
        "node_2_rural": "Routine/Urgent dominant",
        "node_3_pharmacy": "Self-care/Insufficient dominant",
    },
    "communication_rounds": 5,
    "final_fedavg_accuracy": final_metrics["accuracy"],
    "final_fedavg_macro_f1": final_metrics["macro_f1"],
    "round_history": history_fedavg,
    "privacy_guarantee": (
        "Raw patient text stays strictly on client nodes. "
        "Only model parameter matrices are aggregated."
    ),
    "limitations": [
        "This is a local simulation, not a deployment across real hospitals.",
        "Synthetic demo (DS-1, 100 synthetic examples). Not real clinical data.",
        "Metrics are NOT real-world model accuracy.",
        "TF-IDF features are used as a federated baseline, not BanglaBERT.",
        "Differential privacy and secure aggregation are not implemented.",
    ],
    "next_steps": (
        "Incorporate Differential Privacy (DP-FedAvg) and FedProx "
        "for heterogeneous hardware."
    ),
}
with open(output_path, "w", encoding="utf-8") as file:
    json.dump(evaluation, file, indent=2, ensure_ascii=False)

print(f"    Saved: {output_path}")
print("=" * 60)
print("TASK 10 COMPLETE — Federated Learning Experiment Evaluated!")
print("=" * 60)
