# ADR-0001: Manual DI container over a framework

- **Status:** Accepted
- **Date:** 2026-06-08
- **Deciders:** Ajay Girolkar

## Context
The app wires ~20 repositories (Live/Mock/Cached), security services, and per-screen use cases. We need a single, reviewable composition root with compile-time safety, and the house rule is "no 3rd-party deps unless needed."

## Decision
Use one `@MainActor AppContainer` with manual constructor injection: shared stateful nodes as `lazy var`, use cases as `func make…()` factories. No Swinject/Resolver/Factory.

## Alternatives considered
| Option | Pros | Cons | Why not |
|--------|------|------|---------|
| Swinject/Resolver | terse registration, scoping | runtime registration → missing-dep crashes at runtime, reflection, a dependency | loses compile-time safety on a money app |
| Factory | property-wrapper ergonomics | still a dep + global registry magic | manual is readable at this size |
| Environment-only | SwiftUI-native | leaks graph wiring across views, hard to test the graph | no single seam |

## Consequences
- Positive: compiler catches a missing dependency; one file (`AppContainer`) is the whole graph; trivial to inject Mock + stub authenticators for tests.
- Negative: more boilerplate than a framework; the container file grows — mitigated by factory methods + future `SessionContainer` split (ROADMAP #28).
- Commits us to: keeping the graph acyclic and the container the only place concretes are chosen.
