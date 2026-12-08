// Project 2: FR-006 aircraft reservation exclusivity.
// Generated with the help of GPT-6 (Codex).
// Time slots use half-open intervals [start, end).
// start is acquisition; end is a confirmed release boundary, NOT planned landing.
// An unresolved reservation extends through the observation horizon.

// Domain Model: each mission uses an aircraft; identity is abstract here.
sig Aircraft {}

// Domain Model: a mission has exactly one aircraft.
// Assumption: one reservation episode per Mission atom in this small model.
sig Mission {
    // Domain Model: the aircraft assigned to this mission.
    aircraft: one Aircraft,
    // Domain Model reservation rule: acquisition begins exclusive possession.
    start: one Int,
    // Domain Model reservation rule: release follows confirmed resolution.
    // Assumption: finite traces represent that boundary with an integer slot.
    end: one Int
}

// Assumption: a State is a set of reservation episodes admitted so far.
sig State {
    // FR-006: starts may add a reservation only when exclusivity is preserved.
    reserved: set Mission
}

// Assumption: nonnegative slots and positive durations; no zero-length episodes.
fact ValidIntervals {
    // The specification does not select a clock granularity; slots abstract it.
    all m: Mission | m.start >= 0 and m.start < m.end
}

// FR-006: overlapping reservations for one aircraft must be blocked.
pred exclusive[missions: set Mission] {
    // Domain Model: an aircraft cannot be reserved twice at the same time.
    all disj m, n: missions | m.aircraft = n.aircraft implies
        (m.end <= n.start or n.end <= m.start)
}

// Domain Model: initially, no mission has reserved an aircraft.
pred initialize[s: State] {
    // Assumption: the modeled trace starts before any reservation is admitted.
    no s.reserved
}

// FR-006 / NFR-002: check and admission form one indivisible transition.
// This models a serial transaction; it does not verify database locking code.
pred reserve[old, new: State, m: Mission] {
    // The inductive precondition is a valid existing reservation collection.
    exclusive[old.reserved]
    // FR-006: duplicate starts cannot admit the same episode twice.
    m not in old.reserved
    // FR-006: reject any overlap on the candidate's aircraft.
    all n: old.reserved | n.aircraft = m.aircraft implies
        (n.end <= m.start or m.end <= n.start)
    // NFR-002: successful admission adds exactly this episode, preserving others.
    new.reserved = old.reserved + m
}

// FR-006: interval separation should mean at most one owner at every slot.
assert AtMostOneOwner {
    // Independent pointwise formulation of the interval invariant.
    all s: State | exclusive[s.reserved] implies
        all a: Aircraft, t: Int |
            lone { m: s.reserved | m.aircraft = a and m.start <= t and t < m.end }
}

// FR-006: admitting one request cannot introduce an aircraft conflict.
assert ReservePreservesExclusivity {
    // NFR-002: compare whole states before and after the atomic transition.
    all old, new: State, m: Mission |
        reserve[old, new, m] implies exclusive[new.reserved]
}

// Domain Model: the empty initial state satisfies aircraft exclusivity.
assert InitialStateIsExclusive {
    // Empty reservations cannot contain competing aircraft owners.
    all s: State | initialize[s] implies exclusive[s.reserved]
}

// Assumption about boundaries: confirmed release at slot 3 permits reuse at 3.
pred backToBack {
    // FR-006: different missions may reuse the same aircraft after release.
    some old, new: State, disj m, n: Mission |
        old.reserved = m and m.aircraft = n.aircraft and
        m.start = 1 and m.end = 3 and n.start = 3 and n.end = 5 and
        reserve[old, new, n]
}

// FR-006: independent aircraft can be reserved during the same time interval.
pred differentAircraft {
    // The guard is scoped to aircraft identity, not all missions globally.
    some old, new: State, disj m, n: Mission |
        old.reserved = m and m.aircraft != n.aircraft and
        m.start = 1 and m.end = 4 and n.start = 1 and n.end = 4 and
        reserve[old, new, n]
}

// FR-006: a second mission overlapping the same aircraft must be rejected.
pred overlappingSameAircraft {
    // These intervals share slots 2 and 3, so no reserve transition may exist.
    some old, new: State, disj m, n: Mission |
        old.reserved = m and m.aircraft = n.aircraft and
        m.start = 1 and m.end = 4 and n.start = 2 and n.end = 5 and
        reserve[old, new, n]
}

// FR-006: simultaneous acquisitions for one aircraft cannot both be admitted.
pred simultaneousSameAircraft {
    // The second serialized transaction must see the first reservation.
    some old, new: State, disj m, n: Mission |
        old.reserved = m and m.aircraft = n.aircraft and
        m.start = 1 and m.end = 4 and n.start = 1 and n.end = 3 and
        reserve[old, new, n]
}

// Review experiment: one aircraft per mission alone does not enforce exclusivity.
pred conflictWithoutInvariant {
    // This deliberately omits exclusive to exhibit the missing cross-mission rule.
    some s: State | not exclusive[s.reserved]
}

// Expected SAT: there is an empty valid initial state.
run initialize for 5 but 4 Int expect 1
// Expected SAT: half-open boundaries permit immediate reuse after confirmed release.
run backToBack for 5 but 4 Int expect 1
// Expected SAT: different aircraft may have overlapping reservations.
run differentAircraft for 5 but 4 Int expect 1
// Expected UNSAT: overlapping reservations on one aircraft cannot be admitted.
run overlappingSameAircraft for 5 but 4 Int expect 0
// Expected UNSAT: simultaneous acquisition of the same aircraft is rejected.
run simultaneousSameAircraft for 5 but 4 Int expect 0
// Expected SAT: without the invariant, single-aircraft assignments can conflict.
run conflictWithoutInvariant for 5 but 4 Int expect 1
// Expected UNSAT: no pointwise ownership counterexample in the chosen scope.
check AtMostOneOwner for 5 but 4 Int expect 0
// Expected UNSAT: no admission violates exclusivity in the chosen scope.
check ReservePreservesExclusivity for 5 but 4 Int expect 0
// Expected UNSAT: initialization cannot violate exclusivity.
check InitialStateIsExclusive for 5 but 4 Int expect 0
