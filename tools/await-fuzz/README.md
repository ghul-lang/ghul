# await-fuzz

Looks for async functions that give another result than the same code without
`await`. It writes random functions, each in two forms: one that waits
(`await later(3, x)`) and one with plain calls in the same places
(`later(3, x)`). Both forms log what they evaluate, in order. The two logs have
to be the same, and the same on every target. A program holds many functions, so
one build tests many of them.

The functions don't jump out of a `finally` with `break`, `continue` or `return`:
the targets differ there (#4745).

It isn't part of CI. Run it by hand after a change to how `await`, async function
literals or generators are compiled.

```sh
cd tools/await-fuzz
ghul build
out/native/await-fuzz ~/.cache/await-fuzz --start 1 --programs 4 --tests 60 --targets native,wasm
```

- `--start` is the first seed. The same seed gives the same functions, as long as
  the generator doesn't change.
- `--native-compiler` and `--dotnet-compiler` name the compiler to test. The native
  one also builds for wasm. Without them, `ghul build` chooses.
- `--avoid` leaves out waits that a compiler is known to get wrong: `array` (in an
  array literal), `interpolation`, and `conditional` (on the right of `/\`, `\/`,
  `??` and in the arguments of `&|>` and `||>`).
- `--show <test>` prints one function.
- `--no-reduce` skips the reduction. Without it, up to two findings of each sort
  are made as small as they can be while they still fail, with a build for each
  round.

A finding is one of these:

- *await and plain differ*: the waiting form is compiled wrongly, or, less often,
  the generator writes two forms that don't mean the same.
- *targets differ*: one target gives another result than the others.
- *rejected*: the compiler reports an error for one form only.
- *invalid*: it reports an error for both, which is usually a fault of the
  generator.

`support/support.ghul` holds what the functions call. It is copied into every
program. A new form of expression goes into `src/generator.ghul`: one line with a
`$` for each operand.
