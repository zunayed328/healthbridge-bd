import argparse
import json
import platform
import random
import time
from pathlib import Path

import numpy as np
import torch
import transformers
from datasets import Dataset
from sklearn.metrics import precision_recall_fscore_support
from transformers import (
    AutoModelForSequenceClassification,
    AutoTokenizer,
    DataCollatorWithPadding,
    Trainer,
    TrainingArguments,
)

from eval_utils import (
    LABELS,
    bootstrap_macro_f1_ci,
    compute_metrics,
    file_sha256,
    load_dataset,
    wilson_ci,
)

SEED = 42
MODEL_NAME = "csebuetnlp/banglabert"
ROOT = Path(__file__).resolve().parents[2]
DATASET = ROOT / "ml" / "datasets" / "bengali_triage" / "examples.json"
SPLITS = ROOT / "ml" / "datasets" / "bengali_triage" / "splits_v2.json"
OUTPUT = ROOT / "ml" / "evaluation" / "eval_v2_banglabert.json"
LABEL2ID = {label: index for index, label in enumerate(LABELS)}
ID2LABEL = {index: label for index, label in enumerate(LABELS)}


def seed_everything():
    random.seed(SEED)
    np.random.seed(SEED)
    torch.manual_seed(SEED)


def make_dataset(tokenizer, texts, labels):
    dataset = Dataset.from_dict({
        "text": list(texts),
        "labels": [LABEL2ID[label] for label in labels],
    })

    def tokenize(batch):
        return tokenizer(batch["text"], truncation=True, max_length=128)

    return dataset.map(tokenize, batched=True, remove_columns=["text"])


def summarize(y_true, y_pred, fold_scores):
    result = compute_metrics(y_true, y_pred)
    result["macro_f1_ci_95"] = list(
        bootstrap_macro_f1_ci(y_true, y_pred, seed=SEED)
    )
    result["emergency_fnr_ci_95"] = list(
        wilson_ci(result["emergency_missed"], result["emergency_n"])
    )
    result["emergency_fnr_k_n"] = [
        result["emergency_missed"],
        result["emergency_n"],
    ]
    result["per_fold_macro_f1_mean"] = float(np.mean(fold_scores))
    result["per_fold_macro_f1_std"] = float(np.std(fold_scores))
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--folds", type=int, default=5)
    args = parser.parse_args()
    if not 1 <= args.folds <= 5:
        raise ValueError("--folds must be between 1 and 5")

    seed_everything()
    texts, labels = load_dataset()
    split_data = json.loads(SPLITS.read_text(encoding="utf-8"))
    actual_hash = file_sha256(DATASET)
    if actual_hash != split_data["dataset_sha256"]:
        raise RuntimeError("Dataset SHA-256 does not match splits_v2.json")

    tokenizer = AutoTokenizer.from_pretrained(MODEL_NAME)
    collator = DataCollatorWithPadding(tokenizer=tokenizer)
    pooled_predictions = np.empty(len(labels), dtype=object)
    fold_scores = []
    fold_elapsed = []
    evaluated_indices = []

    for fold in split_data["folds"][: args.folds]:
        started = time.perf_counter()
        train_indices = fold["train_indices"]
        test_indices = fold["test_indices"]
        train_dataset = make_dataset(
            tokenizer, [texts[index] for index in train_indices],
            labels[train_indices],
        )
        test_dataset = make_dataset(
            tokenizer, [texts[index] for index in test_indices],
            labels[test_indices],
        )
        model = AutoModelForSequenceClassification.from_pretrained(
            MODEL_NAME,
            num_labels=len(LABELS),
            id2label=ID2LABEL,
            label2id=LABEL2ID,
        )
        training_args = TrainingArguments(
            output_dir=str(Path.cwd() / "bert_cv_no_checkpoints"),
            eval_strategy="no",
            save_strategy="no",
            learning_rate=2e-5,
            per_device_train_batch_size=8,
            per_device_eval_batch_size=8,
            num_train_epochs=5,
            seed=SEED,
            report_to="none",
            use_cpu=True,
            logging_strategy="no",
        )
        trainer = Trainer(
            model=model,
            args=training_args,
            train_dataset=train_dataset,
            tokenizer=tokenizer,
            data_collator=collator,
        )
        trainer.train()
        prediction = trainer.predict(test_dataset)
        fold_predictions = np.array(
            [LABELS[index] for index in np.argmax(prediction.predictions, axis=-1)]
        )
        pooled_predictions[test_indices] = fold_predictions
        evaluated_indices.extend(test_indices)
        fold_metric = compute_metrics(labels[test_indices], fold_predictions)
        fold_scores.append(fold_metric["macro_f1"])
        elapsed = time.perf_counter() - started
        fold_elapsed.append({"fold": fold["fold"], "seconds": elapsed})
        print(
            f"fold {fold['fold']}: elapsed_seconds={elapsed:.2f} "
            f"macro_f1={fold_metric['macro_f1']:.4f}"
        )
        if elapsed > 900:
            raise RuntimeError(
                f"Fold {fold['fold']} exceeded 15 minutes; stopping before remaining folds."
            )
        del trainer, model

    completed_folds = args.folds
    evaluated_indices = np.array(sorted(evaluated_indices))
    result = summarize(
        labels[evaluated_indices],
        pooled_predictions[evaluated_indices],
        fold_scores,
    )
    print("model | accuracy | macro-F1 (95% CI) | emergency recall k/n | FNR (95% CI)")
    print(
        f"banglabert | {result['accuracy']:.4f} | "
        f"{result['macro_f1']:.4f} "
        f"({result['macro_f1_ci_95'][0]:.4f}, {result['macro_f1_ci_95'][1]:.4f}) | "
        f"{result['emergency_recall_k']}/{result['emergency_n']} | "
        f"{result['emergency_fnr']:.4f} "
        f"({result['emergency_fnr_ci_95'][0]:.4f}, {result['emergency_fnr_ci_95'][1]:.4f})"
    )
    payload = {
        "status": "complete" if completed_folds == 5 else "partial_smoke_test",
        "model_name": MODEL_NAME,
        "dataset_sha256": actual_hash,
        "seed": SEED,
        "n_examples": len(labels),
        "folds_run": completed_folds,
        "metrics": result,
        "fold_elapsed_seconds": fold_elapsed,
        "library_versions": {
            "python": platform.python_version(),
            "torch": torch.__version__,
            "transformers": transformers.__version__,
        },
        "hyperparameters": {
            "learning_rate": 2e-5,
            "batch_size": 8,
            "epochs": 5,
            "max_length": 128,
            "eval_strategy": "no",
            "save_strategy": "no",
        },
        "limitations": [
            "Dataset contains 100 synthetic Bengali examples.",
            "BanglaBERT results are CPU-only and not clinically validated.",
            "No test-fold model selection or checkpoint selection was performed.",
        ],
    }
    OUTPUT.write_text(json.dumps(payload, indent=2), encoding="utf-8")
    print(f"saved: {OUTPUT}")


if __name__ == "__main__":
    main()
