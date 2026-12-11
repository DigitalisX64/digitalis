---
name: agent-team-decomposition
description: Use when a Digitalis task splits into independent, separable slices — several instruction categories to implement, several proxy symbols to cover, several files to research, several candidate fixes to evaluate. Fan out one agent per slice to write its slice as a returned deliverable, then integrate all of them as one batch in the main session and run the expensive gate (full build, host tests, on-device sample/screenshot/prebuilt gate) exactly once. Reach for this before doing separable slices serially.
---

# Decompose into an agent team, then integrate + verify ONCE

When a task splits into **independent, separable slices** of new implementation or analysis — several
instruction categories, several proxy symbols, several files to research, several candidate fixes to evaluate
— prefer this shape over doing the slices serially or building/gating each one on its own:

1. **Fan out an agent team**, one agent per slice. Each agent *researches and writes* its slice — the actual
   code (handlers, encoders, tests) plus the verification it did (ARM ARM encodings checked against the
   assembler, allowlist/op availability confirmed, expected values computed) — and **returns it as a reviewed
   deliverable (text), not by editing the tree directly.** Direct parallel edits to the shared files (e.g.
   `heavy_optimizer/arm64/frontend.{h,cc,tests.cc}`) collide; returning deliverables avoids the conflict and
   lets the integrator see every slice before anything lands.
2. **The main session integrates all deliverables as ONE batch**, then runs the expensive gate **a single
   time** over the combined result: one `m libberberis_arm64 libberberis_riscv64 berberis_arm64_host_tests`,
   one full `Arm64*` host run, one on-device gate (`test-samples.sh` liveness + `--screenshots` + codecs +
   `test-prebuilts.sh`). This is the whole point — the slow serial part (full build, 2400+ host tests, device
   deploy + sample/screenshot/prebuilt gate, tens of minutes) runs **once**, not once per slice, collapsing N
   verification cycles into one.
3. **Integration is adversarial reconciliation, not copy-paste.** The main session owns everything no single
   agent can see and must independently re-verify every agent's claims against ground truth (the assembler,
   the ARM ARM, the *current* files) before the gate. Real defects surface only here: cross-slice interactions
   (region-count/aggregate tests that span categories — recompute from the actual combined instruction set; an
   agent that only knows its own slice will undercount), duplicate/colliding helper or encoder definitions, a
   slice's hardcoded test constants being wrong (assemble to confirm), and codegen that passes an agent's
   reasoning but trips a real build/runtime check (e.g. a `MemoryOperand` vs assembler-`Operand` type, or a
   recovery-block split stranding a CMPXCHG FLAGS output → `lifetime.h reg_class_` CHECK). Treat agent
   deliverables as *proposed and self-attested*, never as verified.
This pattern landed the heavy-optimizer coverage expansion (`af915dff`: REV/CLS/SBFIZ, UDIV/SDIV/UMULH/SMULH,
SIMD modified-imm + DUP, LDXR/STXR/LDAR/STLR) from four parallel agents in one gate pass; the integrator
caught a real reg_class crash, four wrong test encodings, and a region-test the slice agents missed. **Reach
for it first** on any task that fans out cleanly; fall back to inline serial work only when the slices are
interdependent or too small to parallelize.
