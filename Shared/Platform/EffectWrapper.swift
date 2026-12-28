/// Marks a type whose members are the only code that performs a raw side effect, or the only code
/// that names the key or path of one piece of stored state. `scripts/check-manifest.py` requires
/// every member of a conforming type to have a row in `docs/effects.tsv`; a conforming protocol
/// stands for its implementations. `docs/effects.md` has the rule.
protocol EffectWrapper {}
