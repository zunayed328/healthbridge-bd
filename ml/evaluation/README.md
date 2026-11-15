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
- banglabert_results.json → BanglaBERT fine-tuning results
- federated_results_synthetic_demo.json → Flower FedAvg synthetic demo results

### Next Steps
1. Expand dataset to 500+ examples
2. Improve BanglaBERT results with a larger, clinically reviewed dataset
3. Implement Flower federated learning
4. Compare: Local vs FedAvg vs FedProx

### BanglaBERT Task 9 Result
- Test accuracy: 60.0%
- Test Macro F1: 0.5410
- Emergency false-negative rate: 100.0% (2/2 missed)

The emergency false-negative result is unsafe and the model must not be
used for clinical deployment. The apparent Macro F1 improvement over the
TF-IDF baseline is indicative only because the evaluation set contains
just 10 synthetic examples.

### Federated Learning Task 10 Result
- Synthetic demo (DS-1, 100 synthetic examples). Not real clinical data. Metrics are NOT real-world model accuracy.
- Framework: Flower (flwr) 1.8.0
- Clients: 3 simulated Non-IID healthcare nodes
- Communication rounds: 5
- Previous headline metrics are superseded and must not be presented as real-world accuracy.

This is a local simulation, not a deployment across real hospitals. Raw
text remains in each simulated client partition, but differential privacy
and secure aggregation are not implemented. The federated baseline uses
TF-IDF features rather than BanglaBERT.
