"""
HealthBridge BD — Bengali Triage Classifier
Task 9: BanglaBERT Fine-Tuning Script

Model: csebuetnlp/banglabert
Target: Compare semantic BERT classification against TF-IDF baseline.

All evaluations are honest, reproducible, and saved to ml/evaluation/.
"""

import json
import random
import sys
from collections import Counter
from pathlib import Path

import numpy as np

if sys.platform == "win32":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")

import evaluate
import torch
from datasets import Dataset
from sklearn.metrics import classification_report
from sklearn.model_selection import train_test_split
from transformers import (
    AutoModelForSequenceClassification,
    AutoTokenizer,
    DataCollatorWithPadding,
    Trainer,
    TrainingArguments,
)

RANDOM_SEED = 42
MODEL_NAME = "csebuetnlp/banglabert"
LABEL_NAMES = ["emergency", "urgent", "routine", "self_care", "insufficient"]
LABEL2ID = {name: index for index, name in enumerate(LABEL_NAMES)}
ID2LABEL = {index: name for index, name in enumerate(LABEL_NAMES)}

random.seed(RANDOM_SEED)
np.random.seed(RANDOM_SEED)
torch.manual_seed(RANDOM_SEED)

print("=" * 60)
print("HealthBridge BD — Bengali Triage Classifier")
print("Model: csebuetnlp/banglabert Fine-Tuning")
print("=" * 60)

print("\n[1] Loading dataset...")
dataset_path = Path(__file__).parent.parent / "datasets" / "bengali_triage" / "examples.json"
with open(dataset_path, encoding="utf-8") as file:
    data = json.load(file)

texts = [item["text"] for item in data]
labels_text = [item["label"] for item in data]
labels = [LABEL2ID[label] for label in labels_text]
print(f"    Total examples: {len(texts)}")
print(f"    Label distribution: {dict(Counter(labels_text))}")
print(f"    Target classes (5): {LABEL_NAMES}")

print("\n[2] Splitting dataset (80/10/10 ratio)...")
X_trainval, X_test, y_trainval, y_test = train_test_split(
    texts, labels, test_size=0.10, random_state=RANDOM_SEED, stratify=labels
)
X_train, X_val, y_train, y_val = train_test_split(
    X_trainval,
    y_trainval,
    test_size=0.1111,
    random_state=RANDOM_SEED,
    stratify=y_trainval,
)
print(f"    Train size: {len(X_train)} examples")
print(f"    Val size:   {len(X_val)} examples")
print(f"    Test size:  {len(X_test)} examples")

print(f"\n[3] Loading tokenizer for '{MODEL_NAME}'...")
tokenizer = AutoTokenizer.from_pretrained(MODEL_NAME)


def prepare_dataset(texts_list, labels_list):
    dataset = Dataset.from_dict({"text": texts_list, "labels": labels_list})

    def tokenize(examples):
        return tokenizer(examples["text"], truncation=True, max_length=128)

    return dataset.map(tokenize, batched=True, remove_columns=["text"])


train_dataset = prepare_dataset(X_train, y_train)
val_dataset = prepare_dataset(X_val, y_val)
test_dataset = prepare_dataset(X_test, y_test)
print("    Tokenization complete.")

accuracy_metric = evaluate.load("accuracy")
f1_metric = evaluate.load("f1")


def compute_metrics(eval_pred):
    logits, labels_array = eval_pred
    predictions = np.argmax(logits, axis=-1)
    accuracy = accuracy_metric.compute(
        predictions=predictions, references=labels_array
    )["accuracy"]
    macro_f1 = f1_metric.compute(
        predictions=predictions,
        references=labels_array,
        average="macro",
    )["f1"]
    return {"accuracy": round(accuracy, 4), "macro_f1": round(macro_f1, 4)}


print(f"\n[5] Loading model weights for '{MODEL_NAME}'...")
model = AutoModelForSequenceClassification.from_pretrained(
    MODEL_NAME,
    num_labels=len(LABEL_NAMES),
    id2label=ID2LABEL,
    label2id=LABEL2ID,
)

output_dir = Path(__file__).parent.parent / "models" / "banglabert_triage"
output_dir.mkdir(parents=True, exist_ok=True)
training_args = TrainingArguments(
    output_dir=str(output_dir),
    evaluation_strategy="epoch",
    save_strategy="epoch",
    learning_rate=2e-5,
    per_device_train_batch_size=8,
    per_device_eval_batch_size=8,
    num_train_epochs=5,
    weight_decay=0.01,
    load_best_model_at_end=True,
    metric_for_best_model="macro_f1",
    greater_is_better=True,
    logging_steps=5,
    seed=RANDOM_SEED,
    report_to="none",
    use_cpu=True,
)

trainer = Trainer(
    model=model,
    args=training_args,
    train_dataset=train_dataset,
    eval_dataset=val_dataset,
    tokenizer=tokenizer,
    data_collator=DataCollatorWithPadding(tokenizer=tokenizer),
    compute_metrics=compute_metrics,
)

print("\n[7] Fine-tuning BanglaBERT (5 epochs)...")
train_result = trainer.train()
print("    Training completed!")

print("\n[8] Evaluating on Test Set...")
test_metrics = trainer.evaluate(test_dataset)
test_accuracy = float(test_metrics["eval_accuracy"])
test_macro_f1 = float(test_metrics["eval_macro_f1"])
print(f"    Test Accuracy: {test_accuracy:.4f}")
print(f"    Test Macro F1: {test_macro_f1:.4f}")

prediction_result = trainer.predict(test_dataset)
test_predictions = np.argmax(prediction_result.predictions, axis=-1)
print("\n    Detailed Test Classification Report:")
print(
    classification_report(
        y_test, test_predictions, target_names=LABEL_NAMES, zero_division=0
    )
)

print("\n[9] Emergency False Negative Rate Analysis:")
emergency_id = LABEL2ID["emergency"]
emergency_total = sum(label == emergency_id for label in y_test)
emergency_missed = sum(
    actual == emergency_id and predicted != emergency_id
    for actual, predicted in zip(y_test, test_predictions)
)
emergency_fnr = emergency_missed / emergency_total if emergency_total else 0.0
print(f"    Total Emergency cases in test: {emergency_total}")
print(f"    Missed Emergency cases (FN):    {emergency_missed}")
print(
    f"    Emergency False Negative Rate:  {emergency_fnr:.4f} "
    f"({emergency_fnr * 100:.1f}%)"
)

print("\n[10] Comparison with TF-IDF Baseline:")
baseline_file = Path(__file__).parent.parent / "evaluation" / "baseline_results.json"
with open(baseline_file, encoding="utf-8") as file:
    baseline = json.load(file)
tfidf_f1 = float(baseline["test_macro_f1"])
tfidf_accuracy = float(baseline["test_accuracy"])
f1_difference = test_macro_f1 - tfidf_f1
print(f"    TF-IDF Baseline Macro F1:  {tfidf_f1:.4f}  | Accuracy: {tfidf_accuracy:.4f}")
print(f"    BanglaBERT Fine-Tuned F1:  {test_macro_f1:.4f}  | Accuracy: {test_accuracy:.4f}")
print(
    f"    Improvement in Macro F1:  "
    f"{'+' if f1_difference >= 0 else ''}{f1_difference:.4f} "
    f"({'+' if f1_difference >= 0 else ''}{f1_difference * 100:.1f}%)"
)

print("\n[11] Saving evaluation JSON...")
evaluation = {
    "model_name": MODEL_NAME,
    "architecture": "BanglaBERT (Transformer)",
    "num_epochs": 5,
    "learning_rate": 2e-5,
    "batch_size": 8,
    "random_seed": RANDOM_SEED,
    "dataset_size": len(texts),
    "train_size": len(X_train),
    "val_size": len(X_val),
    "test_size": len(X_test),
    "test_accuracy": round(test_accuracy, 4),
    "test_macro_f1": round(test_macro_f1, 4),
    "emergency_test_cases": int(emergency_total),
    "emergency_missed": int(emergency_missed),
    "emergency_fnr": round(emergency_fnr, 4),
    "baseline_comparison": {
        "tfidf_macro_f1": round(tfidf_f1, 4),
        "banglabert_macro_f1": round(test_macro_f1, 4),
        "macro_f1_improvement": round(f1_difference, 4),
    },
    "limitations": [
        "Dataset size is 100 examples — small sample size for deep learning",
        "Synthetic data — real patient queries may contain dialects or typos",
        "Trained on CPU — batch size limited to 8",
        "Requires further validation on real clinic data before deployment",
    ],
    "next_step": "Federated Learning with Flower (3 simulated hospital nodes)",
}
evaluation_file = Path(__file__).parent.parent / "evaluation" / "banglabert_results.json"
with open(evaluation_file, "w", encoding="utf-8") as file:
    json.dump(evaluation, file, indent=2, ensure_ascii=False)
print(f"    Saved: {evaluation_file}")

print("\n[12] Testing Sample Inferences:")


def predict_symptom(text_input):
    inputs = tokenizer(text_input, return_tensors="pt", truncation=True, max_length=128)
    with torch.no_grad():
        outputs = model(**inputs)
        probabilities = torch.softmax(outputs.logits, dim=-1)[0]
        prediction_index = torch.argmax(probabilities).item()
    return ID2LABEL[prediction_index], float(probabilities[prediction_index])


for query in [
    "আমার প্রচণ্ড বুক ব্যথা এবং শ্বাস নিতে পারছি না",
    "তিন দিন ধরে ডায়রিয়া ও পাতলা পায়খানা হচ্ছে",
    "সাধারণ সর্দি কাশি আছে জ্বর নেই",
    "ডাক্তারের সিরিয়াল নিতে চাই নিয়মিত চেকআপ",
    "অসুস্থ লাগছে",
]:
    prediction, confidence = predict_symptom(query)
    print(f"    Query:     '{query}'")
    print(f"    Predicted: {prediction} (Confidence: {confidence * 100:.1f}%)\n")

print("=" * 60)
print("TASK 9 COMPLETE — BanglaBERT Fine-Tuning Evaluated!")
print("=" * 60)
