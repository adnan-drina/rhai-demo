#!/usr/bin/env bash
# Functional test of platform-model-qwen3-8-27b-fp8. Run it with: ./deployment/deploy.sh test --component platform-model-qwen3-8-27b-fp8
# Prove the same as for the promoted model: a visible answer, streaming, token usage and tool calling. Only evaluators may call a candidate, so it uses their account and budget.
# Side effects: requests one token that expires after 10 minutes and one key, which it revokes at every end. Sends three short prompts with synthetic text. Needs the GPU worker for candidates.
# shellcheck source=platform-model-qwen3-8-27b.sh
source "$root/deployment/tests/functional/platform-model-qwen3-8-27b.sh"
test_platform_model_qwen3_8_27b_fp8() {
    budget=$(evaluator_subscription qwen3-8-27b-fp8) || stop FAIL "The account model-evaluator does not have exactly one subscription for this model" "Compare the subscriptions with Git."
    model_answers qwen3-8-27b-fp8 model-evaluator model-evaluation "$budget"
}
