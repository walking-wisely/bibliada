# App-start flow graph: passes 0 and 1

Draft for the owner. Written from the invariants and step list in `../app-start/README.md`, not from
the code. The tool and its spec are outside this repository.

- `as:start_visible` is a target with no bound yet. The owner sets one, or says there is none.
- The end states, the five actors and the facts are proposals until the owner approves them.
- Nothing past pass 1 has been run: no node contracts, assumptions per node or failure modes.
