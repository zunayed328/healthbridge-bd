# HealthBridge BD Triage Evaluation V2

## Protocol

The unchanged DS-1 dataset contains 100 synthetic Bengali examples. Evaluation
uses seed 42 and five `StratifiedGroupKFold` folds built from connected
components of char-word TF-IDF cosine similarity greater than 0.8. The
dataset SHA-256 is recorded in both V2 result files. Text vectorizers and
models are fitted only on each fold's training indices.

The fixed classical settings are 30 FedAvg rounds, 5 local steps per round,
3 simulated nodes, Dirichlet alpha 0.5, learning rate 0.5, L2 1e-3, and a
HashingVectorizer with 2^13 features. The BanglaBERT settings come from
`ml/notebooks/02_banglabert_finetune.py`: 5 epochs, learning rate 2e-5,
batch size 8, and max length 128. BanglaBERT uses no checkpoint saving,
evaluation during training, or test-fold model selection.

The rules-only baseline copies the emergency rule logic from
`backend/app/services/triage_service.py`; no urgent keyword list exists in
that service, so the rules-only baseline predicts `insufficient` when no
copied emergency rule matches.

## Final comparison

| Model | Accuracy | Macro-F1 (bootstrap 95% CI) | Emergency recall | Emergency FNR (Wilson 95% CI) |
|---|---:|---:|---:|---:|
| Majority | 0.1500 | 0.0801 (0.0456–0.1142) | 4/20 | 0.8000 (0.5840–0.9193) |
| Rules-only | 0.2600 | 0.1745 (0.1181–0.2187) | 9/20 | 0.5500 (0.3421–0.7418) |
| TF-IDF + LogisticRegression | 0.4900 | 0.4883 (0.3737–0.5799) | 7/20 | 0.6500 (0.4329–0.8188) |
| Local-only node majority | 0.2700 | 0.2769 (0.1716–0.3659) | 8/20 | 0.6000 (0.3866–0.7812) |
| Centralized hashing + logistic | 0.4300 | 0.4337 (0.3350–0.5192) | 6/20 | 0.7000 (0.4810–0.8545) |
| FedAvg hashing + logistic | 0.4700 | 0.4770 (0.3740–0.5688) | 8/20 | 0.6000 (0.3866–0.7812) |
| BanglaBERT | 0.3900 | 0.4024 (0.3158–0.4803) | 2/20 | 0.9000 (0.6990–0.9721) |

FedAvg fold-test macro-F1 values across rounds had minimum 0.0522 and maximum
0.6027. Mean round 1 was 0.1904 and mean round 30 was 0.4715. The curve
changed across rounds, and rounds were not selected using test performance.

## Leakage and comparability problems in old experiments

- The old federated script built fixed, overlapping node partitions by
  concatenating label slices; examples could occur in more than one node.
- The old federated script made one train/test split after constructing those
  partitions rather than enforcing disjoint nodes per training fold.
- The old federated vectorizer was fitted on all text, including test text,
  before local training.
- The old local fits converged independently and were averaged once per
  round, making repeated communication rounds effectively irrelevant.
- The old BanglaBERT and TF-IDF experiments used different split definitions,
  so their headline scores were not a fair paired comparison.
- Flower was used as a client base class and local simulation facade; it did
  not provide a realistic multi-institution deployment.

## Limitations

- The dataset has 100 synthetic examples and a small test size per fold.
- Confidence intervals are wide because the dataset is small.
- Federated nodes are local simulations, not real institutions.
- The local-only pooled metric is a majority vote across simulated node models.
- No differential privacy or secure aggregation is implemented.
- No clinical validation, real hospital network, or deployment evaluation was
  performed.

## What the old results no longer support

The old headline TF-IDF, BanglaBERT, and Flower/FedAvg numbers are superseded
by the grouped five-fold results in this document. The old results do not
support claims of clinical safety, real-patient generalization, production
federated-learning superiority, or BanglaBERT clinical usefulness.
