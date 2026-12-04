# ADR 0001 · Pull-based invalidation

Status: Draft

## Context

QuantLib delivers change notifications to registered observers. Observers unregister when they are destroyed. MoonBit uses garbage collection, and a subject's strong references to its observers would keep abandoned instruments and curves alive. Eager notifications would also repeat work when several quotes change before the next valuation.

## Decision

An observable embeds a `Node` and exposes it through the `Observable` trait. The node holds strong references to its upstream dependencies. Dependents own their upstream links, so an upstream object can stay live while unused downstream objects are collected.

`Node::touch` advances the process-wide revision and stamps the changed node. On demand, `Node::verify` walks upstream and records the newest reachable change in `changed_at`. It then sets `verified_at` to the current global revision. A shared dependency is verified once per revision even when multiple paths reach it. The first read after a batch of updates sees the newest values in the batch. An unrelated update triggers verification on the next read, and cached values with the same `changed_at` remain usable.

`LazyObject[T]` binds a fallible calculation to a node and retains the last successful value and its change revision. A failed calculation propagates its error and can be retried on the next read. The graph is acyclic. Registration rejects cycles and duplicate registration leaves the revision unchanged. A handle owns a stable node and replaces its upstream link when relinked.

## Usage

1. Give each source a node. Call `touch` after changing the value exposed by the source.
2. Call `register_with` on the downstream node for each input used by its calculation. Register the handle's node when the input can be relinked.
3. For a cached value, put the calculation in a `LazyObject[T]` and expose it through `get`. Keep market inputs stable during a synchronous valuation. Mutate settings, quotes, and links between reads.
4. Set an explicit evaluation date in valuations that use global settings. Register with `Settings::node()` when a calculation reads settings. Use `with_saved_settings` in tests to restore the previous settings on normal return or on a raised error.

The initial API targets a single evaluation context per process. Synchronization for shared graph mutation would need a separate contract.

## Validation

The European option test builds a risk-free and a dividend curve from separate quotes. Changing the risk-free quote recalculates the risk-free rate and option price on the next read. The dividend curve keeps its cached rate. Repeated reads in the same revision reuse the cached price and verification results. The test compares both prices with QuantLib-Python 1.44 at a relative tolerance of `1e-12`. [Vertical slice](../../qltest/vertical_slice/vertical_slice_test.mbt) · [Reference data](../../testdata/vertical_slice.json)
