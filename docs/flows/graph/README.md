# App-start flow graph: passes 0 and 1

Draft for the owner. Written from the invariants and step list in `../app-start/README.md`, not from
the code. The tool and its spec are outside this repository.

- `as:start_visible` is bounded at 2 s, under two conditions: no CPU contention and enough resources.
- `invariant_node.tsv` states for each invariant and step whether the step establishes it, preserves it, or is not involved and why.
- The end states, the five actors and the facts are proposals until the owner approves them.
- Nothing past pass 1 has been run: no node contracts, assumptions per node or failure modes.
