# ML Evaluation Results — HealthBridge BD

## DS-1 Baseline: TF-IDF + Logistic Regression

### Purpose
This is the BASELINE model before BanglaBERT fine-tuning.
Results on a small synthetic dataset of 100 examples.

### Important Disclaimer
- Dataset is synthetic (team-created)
- 100 examples is too small for reliable evaluation
- Results are indicative only
- Real validation requires 500+ examples per class
- Must be validated by medical professional before deployment

### Metrics Tracked
- Accuracy
- Macro F1 Score (primary metric)
- Per-class Precision, Recall, F1
- Emergency False Negative Rate (critical safety metric)

### Why Emergency FNR Matters
Missing an emergency case (false negative) is the most
dangerous error. A model that misclassifies
"heart attack symptoms" as "self_care" could cause death.
This metric must be minimized above all others.

### Evaluation Files
- baseline_results.json → TF-IDF baseline results
- (coming) banglaBERT_results.json → fine-tuned model
- (coming) federated_results.json → federated learning

### Next Steps
1. Expand dataset to 500+ examples
2. Fine-tune BanglaBERT
3. Implement Flower federated learning
4. Compare: Local vs FedAvg vs FedProx
