# HealthBridge BD Triage Evaluation V2

## Protocol

This evaluation uses the unchanged 100-example DS-1 dataset and fixed seed
42. Five `StratifiedGroupKFold` folds were generated from connected
components of char-word TF-IDF cosine similarity greater than 0.8. The
dataset SHA-256 is recorded in both V2 result files. Vectorizers and models
are fitted only on each fold's training indices.

The rules-only baseline was skipped because the triage service does not
expose module-level emergency or urgent keyword lists. Its rules are local
function data and were not duplicated or modified for this evaluation.

## Final comparison

| Model | Accuracy | Macro-F1 (bootstrap 95% CI) | Emergency recall | Emergency FNR (Wilson 95% CI) |
|---|---:|---:|---:|---:|
| Majority | 0.1500 | 0.0801 (0.0456–0.1142) | 4/20 | 0.8000 (0.5840–0.9193) |
| TF-IDF + LogisticRegression | 0.4900 | 0.4883 (0.3737–0.5799) | 7/20 | 0.6500 (0.4329–0.8188) |
| Local-only node majority | 0.2700 | 0.2716 (0.1722–0.3623) | 7/20 | 0.6500 (0.4329–0.8188) |
| Centralized hashing + logistic | 0.4900 | 0.4884 (0.3816–0.5791) | 7/20 | 0.6500 (0.4329–0.8188) |
| FedAvg hashing + logistic | 0.5400 | 0.5497 (0.4467–0.6407) | 11/20 | 0.4500 (0.2582–0.6579) |
| BanglaBERT | 0.3900 | 0.4024 (0.3158–0.4803) | 2/20 | 0.9000 (0.6990–0.9721) |

The classical rows are from `eval_v2_classical.json`; the BanglaBERT row is
from `eval_v2_banglabert.json`. The local-only pooled result is a majority
vote across the three simulated node models for each held-out example.

FedAvg convergence varied across the fixed 30 rounds: macro-F1 minimum
0.0522, maximum 0.6919, mean round 1 0.1325, and mean round 30 0.5332.
Rounds were not selected using test performance.

## Leakage and comparability problems in the old experiments

- The old federated script built fixed, overlapping node partitions by
  concatenating label slices; examples could occur in more than one node.
- The old federated script made a single train/test split after constructing
  those partitions, rather than enforcing disjoint node assignment per
  training fold.
- The old federated vectorizer was fitted on all text, including test text,
  before local training.
- The old local fits converged independently and were averaged once per
  round, making repeated communication rounds effectively irrelevant.
- The old BanglaBERT and TF-IDF experiments used different, non-overlapping
  train/validation/test split definitions, so their headline scores were not
  a fair paired comparison.
- Flower was used as a client base class and local simulation facade; it did
  not provide a realistic multi-institution deployment.

## What we can and cannot claim

We can report the fixed-seed, grouped five-fold results above for this
100-example synthetic dataset. Under this protocol, FedAvg's pooled macro-F1
and emergency recall are numerically higher than both the local-only majority
and centralized hashing references. BanglaBERT is numerically below the
classical TF-IDF result, and its emergency recall is 2/20.

We cannot claim clinical safety, generalization to real patients, superiority
of federated learning in production, or that BanglaBERT is clinically useful.
The BanglaBERT and TF-IDF macro-F1 bootstrap intervals overlap
(0.3158–0.4803 versus 0.3737–0.5799), so the observed difference is not
larger than the reported uncertainty intervals. The data are synthetic and
small, and no differential privacy, secure aggregation, or real hospital
network was evaluated.
