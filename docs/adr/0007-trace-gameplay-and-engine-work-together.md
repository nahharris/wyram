# Trace gameplay and engine work together

Finding and testing optimizations is a primary purpose of the development tools. A slow frame alone cannot tell an agent whether terrain arrived late, a mesh waited for upload or the GPU spent too long drawing. Connect play inputs, simulation decisions, state changes, messages, native batches and rendered results so a developer can follow causes backward and consequences forward.

## What developers can inspect

- Elixir processes, mailboxes, supervision, scheduling, allocation, garbage collection and contention.
- Region ownership, chunk contents and revisions, persistence and packed voxel operations.
- Plugin and ability decisions, collision queries and native batches.
- Message queues, latency, coalescing and drops between engine and client.
- Meshes, draw calls, GPU passes and resources, memory residency, bandwidth, shader diagnostics and frame budgets.

Expose structured, searchable evidence and targeted deep captures through the same contracts for agents and humans. Explanations must distinguish measured causes from hypotheses and identify missing evidence. For example, a slow step with nine abilities does not establish which callback was expensive.

## How an optimization earns a performance claim

An agent must be able to establish a baseline, investigate a bottleneck with CPU samples, flame graphs and focused captures, identify relevant source locations where available, change the code and repeat the experiment. A versioned library of [play scenarios](0004-preserve-the-experiment-across-changes.md) gives each workload correctness checks, budgets and regression tolerances. Machine-readable comparisons must show the first meaningful change in behavior or cost and regressions beyond the intended improvement.

Deep tracing can change the bottleneck. Measure the overhead of each profiling level and validate gains on matched runs with minimal or no instrumentation. Report inconclusive evidence as such. All instrumentation remains subject to [release isolation](0002-development-tools-stay-out-of-releases.md).

For acceptance, give a coding agent a real symptom without revealing the cause. It must use Wyram's tools to find and fix the bottleneck, demonstrate a measurable improvement on the same workload and verify that gameplay stayed the same.
