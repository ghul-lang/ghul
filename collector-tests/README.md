# Collector tests

Programs that test the garbage collector in the core library, which a native
program uses when it is built with `--llvm-collector ghul`. Each one holds
references in a place the collector has to find them, or asks for memory in a
way it has to serve.

Run them with the `collector` configuration, once as they are and once
collecting at every allocation:

```sh
dotnet ghul-test --config collector collector-tests
COLLECT_EVERY=1 dotnet ghul-test --config collector collector-tests
```

The nightly run does both (`.github/workflows/nightly-wasm.yml`). CI doesn't run
these tests on a pull request.

With `COLLECT_EVERY=1` a program collects at every allocation and overwrites
what it frees, so a reference the collector missed shows as wrong output or a
crash.

`starts-a-thread` expects what this collector does. The others print the same
with the default collector.
