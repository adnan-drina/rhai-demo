# Benchmark definitions

The same measurements for every model, so results can be compared. [EvalHub](../../model-services/evaluation/README.md) runs them in the project `model-evaluation` and records the results in MLflow. All use synthetic prompts of 2,000 tokens and answers of 256.

| File | Question |
| --- | --- |
| [latency.json](latency.json) | How fast does one user get an answer? |
| [concurrency.json](concurrency.json) | How does that change with eight users at once? |
| [throughput.json](throughput.json) | How much can this GPU serve in total? |
| [capability.json](../evaluation/capability.json) | How well does the model follow instructions? |

Each performance run is limited to three minutes. The capability run uses the standard collection `instruction-following-v1`.

> **Status, 2026-12-24** — Checked against the published API of EvalHub 3.6. Not run yet. Task 006 runs them through restricted Models-as-a-Service access.

Replace `MODEL_URL` with the address of the model. Keep the credential in a Secret named `model-access` in `model-evaluation`. Never write either into these files.
