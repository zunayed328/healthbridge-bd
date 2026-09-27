"""
HealthBridge BD — Bengali Triage Classifier Baseline
DS-1: TF-IDF + Logistic Regression Baseline Model

Research Question:
Can a TF-IDF + Logistic Regression model classify
Bengali symptom descriptions into 5 triage categories?

This is the BASELINE before BanglaBERT fine-tuning.
All results are honest. No inflated claims.

Author: Mohammad Zunayed — BUBT CSE Data Science
"""

import json
import random
import sys
from collections import Counter
from pathlib import Path

import numpy as np

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

RANDOM_SEED = 42
random.seed(RANDOM_SEED)
np.random.seed(RANDOM_SEED)

print("=" * 60)
print("HealthBridge BD — Bengali Triage Classifier")
print("Baseline Model: TF-IDF + Logistic Regression")
print("=" * 60)

print("\n[1] Loading dataset...")
dataset_path = (
    Path(__file__).parent.parent / "datasets" / "bengali_triage" / "examples.json"
)
with open(dataset_path, encoding="utf-8") as f:
    data = json.load(f)

texts = [item["text"] for item in data]
labels = [item["label"] for item in data]
print(f"    Total examples: {len(texts)}")
print(f"    Label distribution: {dict(Counter(labels))}")
print(f"    Unique labels: {sorted(set(labels))}")

print("\n[2] Splitting dataset...")
from sklearn.model_selection import train_test_split

X_trainval, X_test, y_trainval, y_test = train_test_split(
    texts, labels, test_size=0.20, random_state=RANDOM_SEED, stratify=labels
)
X_train, X_val, y_train, y_val = train_test_split(
    X_trainval,
    y_trainval,
    test_size=0.25,
    random_state=RANDOM_SEED,
    stratify=y_trainval,
)
print(f"    Train: {len(X_train)} examples")
print(f"    Val:   {len(X_val)} examples")
print(f"    Test:  {len(X_test)} examples")

print("\n[3] Building TF-IDF features...")
from sklearn.feature_extraction.text import TfidfVectorizer

vectorizer = TfidfVectorizer(
    analyzer="char_wb",
    ngram_range=(2, 4),
    max_features=5000,
    min_df=1,
    sublinear_tf=True,
)
X_train_tfidf = vectorizer.fit_transform(X_train)
X_val_tfidf = vectorizer.transform(X_val)
X_test_tfidf = vectorizer.transform(X_test)
print(f"    Vocabulary size: {len(vectorizer.vocabulary_)}")
print(f"    Feature matrix shape: {X_train_tfidf.shape}")

print("\n[4] Training Logistic Regression...")
from sklearn.linear_model import LogisticRegression

model = LogisticRegression(
    max_iter=1000,
    random_state=RANDOM_SEED,
    class_weight="balanced",
    C=1.0,
)
model.fit(X_train_tfidf, y_train)
print("    Training complete.")

print("\n[5] Validation Set Results:")
print("-" * 40)
from sklearn.metrics import (
    accuracy_score,
    classification_report,
    confusion_matrix,
    f1_score,
)

y_val_pred = model.predict(X_val_tfidf)
val_accuracy = accuracy_score(y_val, y_val_pred)
val_macro_f1 = f1_score(y_val, y_val_pred, average="macro")
print(f"    Accuracy:  {val_accuracy:.4f} ({val_accuracy * 100:.1f}%)")
print(f"    Macro F1:  {val_macro_f1:.4f}")
print()
print("    Per-class report:")
print(classification_report(y_val, y_val_pred))

print("\n[6] Test Set Results (FINAL — not used during training):")
print("-" * 40)
y_test_pred = model.predict(X_test_tfidf)
test_accuracy = accuracy_score(y_test, y_test_pred)
test_macro_f1 = f1_score(y_test, y_test_pred, average="macro")
print(f"    Accuracy:  {test_accuracy:.4f} ({test_accuracy * 100:.1f}%)")
print(f"    Macro F1:  {test_macro_f1:.4f}")
print()
print("    Per-class report:")
print(classification_report(y_test, y_test_pred))

print("\n[7] Confusion Matrix (Test Set):")
print("-" * 40)
label_order = ["emergency", "urgent", "routine", "self_care", "insufficient"]
cm = confusion_matrix(y_test, y_test_pred, labels=label_order)
print("    Rows=Actual, Cols=Predicted")
print(f"    Labels: {label_order}")
print(cm)

print("\n[8] Emergency False Negative Rate (CRITICAL METRIC):")
print("-" * 40)
emergency_actual = [y == "emergency" for y in y_test]
emergency_predicted = [y == "emergency" for y in y_test_pred]
emergency_total = sum(emergency_actual)
if emergency_total > 0:
    emergency_fn = sum(
        1
        for actual, predicted in zip(emergency_actual, emergency_predicted)
        if actual and not predicted
    )
    emergency_fnr = emergency_fn / emergency_total
    print(f"    Emergency examples in test: {emergency_total}")
    print(f"    Missed emergencies (FN):    {emergency_fn}")
    print(
        f"    False Negative Rate:        {emergency_fnr:.4f} "
        f"({emergency_fnr * 100:.1f}%)"
    )
    if emergency_fnr > 0.10:
        print("    ⚠️  WARNING: FNR > 10% — dangerous for real deployment")
    else:
        print("    ✅ FNR acceptable for baseline")
else:
    print("    Not enough emergency examples in test set")

print("\n[9] Saving results...")
eval_dir = Path(__file__).parent.parent / "evaluation"
eval_dir.mkdir(exist_ok=True)
results = {
    "model": "TF-IDF + Logistic Regression",
    "dataset_size": len(texts),
    "train_size": len(X_train),
    "val_size": len(X_val),
    "test_size": len(X_test),
    "random_seed": RANDOM_SEED,
    "label_distribution": dict(Counter(labels)),
    "val_accuracy": round(val_accuracy, 4),
    "val_macro_f1": round(val_macro_f1, 4),
    "test_accuracy": round(test_accuracy, 4),
    "test_macro_f1": round(test_macro_f1, 4),
    "tfidf_vocab_size": len(vectorizer.vocabulary_),
    "tfidf_ngram_range": "2-4 char",
    "tfidf_max_features": 5000,
    "limitations": [
        "Small dataset (100 examples) — results not generalizable",
        "Synthetic data only — not validated on real patient data",
        "TF-IDF cannot capture semantic meaning",
        "Character n-gram may miss medical term context",
        "Needs minimum 500 examples per class for reliable evaluation",
    ],
    "next_steps": [
        "Expand dataset to 500+ examples",
        "Fine-tune BanglaBERT for semantic understanding",
        "Implement federated learning with Flower",
        "Validate with medical professional",
    ],
}
results_path = eval_dir / "baseline_results.json"
with open(results_path, "w", encoding="utf-8") as f:
    json.dump(results, f, indent=2, ensure_ascii=False)
print(f"    Results saved to: {results_path}")

print("\n[10] Sample Predictions:")
print("-" * 40)
test_sentences = [
    "বুকে প্রচণ্ড ব্যথা শ্বাস নিতে পারছি না",
    "সাধারণ সর্দি কাশি আছে দুই দিন ধরে",
    "তিন দিন জ্বর ১০৩ ডিগ্রি",
    "মাথা ব্যথা একটু আছে পানি খেয়েছি",
    "অসুস্থ আছি",
]
test_vec = vectorizer.transform(test_sentences)
predictions = model.predict(test_vec)
probabilities = model.predict_proba(test_vec)
for sent, pred, probs in zip(test_sentences, predictions, probabilities):
    confidence = max(probs) * 100
    print(f"    Input:      {sent}")
    print(f"    Predicted:  {pred} ({confidence:.1f}% confidence)")
    print()

print("=" * 60)
print("BASELINE COMPLETE")
print(f"Test Macro F1: {test_macro_f1:.4f}")
print("Note: Small dataset — results are indicative only")
print("Next: Expand dataset + BanglaBERT fine-tuning")
print("=" * 60)
