# Project 2: Formalizing FR-006

Generated with the help of GPT-6 (Codex).

## Selected behavior

Two missions must not hold overlapping reservations for the same aircraft. The
start check and reservation update must be atomic. This comes from FR-006, the
Domain Model reservation rule, NFR-002, and AC-005 in `../spec.md`.

Other small-model candidates were FR-005 (preflight must match the current saved
revision and validation) and FR-009 (acknowledgements must match the command and
aircraft). FR-006 was selected because it has a small set of entities and a clear
conflicting example.

## Model and interpretation

`aircraft-reservations.als` uses Aircraft, Mission, and State. Each Mission has
one aircraft and a reservation interval. A State contains admitted reservation
episodes. The `exclusive` predicate disallows overlap on the same aircraft;
`reserve` checks that guard and adds exactly one episode as an atomic transition.
`AtMostOneOwner` expresses the guarantee independently as a per-slot owner count.

Intervals are half-open: [start, end). Here `start` means acquisition and `end`
means confirmed release, not the mission's planned operation period. The model
can show future historical release boundaries; it is not a scheduling algorithm
that grants advance permission to use an aircraft based on predicted landing.
An unresolved reservation is represented as extending through the observation
horizon. Confirmed release evidence itself is outside this model.

## Assumptions and scope limits

- Integer slots abstract time; no particular slot duration is specified.
- Starts are nonnegative, and every modeled interval has positive duration.
- One Mission atom represents one reservation episode. Retries would need fresh
  episode identities in an expanded model.
- Aircraft assignment stays fixed during an episode.
- Each `reserve` transition is serialized and indivisible. This is an abstraction
  of the required transaction, not proof that the database implements locking.
- An initial State has no reservations. Unresolved ownership persists to the
  finite observation horizon; a finite endpoint does not authorize automatic
  release.
- Validation, revisions, preflight, telemetry, release-evidence verification,
  crashes, and physical aircraft behavior are outside this one-requirement model.
- Verification is bounded to at most five atoms per user-defined signature and
  four-bit integers (-8 through 7). Results are not an unbounded proof.

## AI review and changes to spec.md

AI generated the Alloy declarations, predicates, assertions, examples, and this
writeup. The model correctly separates each mission's single-aircraft assignment
from the cross-mission exclusivity constraint. It also distinguishes a permitted
back-to-back interval from an overlapping interval. Each Alloy statement has a
comment identifying the relevant specification rule or modeling assumption.

The first executed model parsed and all expected SAT/UNSAT outcomes matched;
no syntax repair was required. The main semantic limit is that the model assumes
atomic admission and the meaning of confirmed release. It cannot establish those
implementation properties by itself. It also abstracts repeat attempts as separate
episodes instead of modeling the full lifecycle.

Formalizing the requirement exposed an important distinction between planned
operation time and actual reservation tenure. Treating the planned mission end as
automatic release would incorrectly allow a second start while the first mission
still has an uncertain outcome. `spec.md` now explicitly says acquisition starts
the reservation, confirmed resolution ends it, and reuse at the confirmed release
boundary is permitted. `conflictWithoutInvariant` also exhibits why assigning one
aircraft to each mission alone does not enforce exclusivity.

## Verification

Executed with Alloy Analyzer 6.2.0 CLI and SAT4J:

```sh
alloy exec -c '*' -o /tmp/project2-formal-results formal/aircraft-reservations.als
```

| Command | Expected | Observed |
| --- | --- | --- |
| initialize | SAT | SAT |
| backToBack | SAT | SAT |
| differentAircraft | SAT | SAT |
| overlappingSameAircraft | UNSAT | UNSAT |
| simultaneousSameAircraft | UNSAT | UNSAT |
| conflictWithoutInvariant | SAT | SAT |
| AtMostOneOwner | No counterexample | UNSAT |
| ReservePreservesExclusivity | No counterexample | UNSAT |
| InitialStateIsExclusive | No counterexample | UNSAT |

The conflict experiment intentionally omits `exclusive`; it is a witness for a
missing constraint, not an accepted operational state. `verification/receipt.json`
and the saved example instances record the actual analyzer results.
