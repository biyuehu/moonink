# MoonInk

Pure MoonBit runtime for Inkle's Ink bytecode (`ink.json` v20 / v21), built with zero third-party dependencies using `moonbitlang/core` only.

## Architecture

- `types.mbt`: Core ADT types (`Value`, `ControlCommand`, `Divert`, `ChoicePoint`, `RuntimeObject`, `Container`).
- `path.mbt`: Path parsing, relative-to-absolute resolution, and `Container` pointer lookup.
- `parser.mbt`: `ink.json` deserialization (`#f`/`#n` metadata, `^` string escaping, commands).
- `state.mbt`: `StoryState`, `CallStackElement`, `Thread`, and `Choice` snapshots.
- `native_fn.mbt`: Built-in arithmetic, comparison, logical, math, and string native functions.
- `vm.mbt`: Dual-mode VM (`Output` / `Evaluation`), `Glue` handling, tags, choices, functions, tunnels, visit counts, and deterministic PRNG.
- `serialize.mbt`: JSON state save/load (`save_state_json` / `load_state_json`).
- `cmd/main/main.mbt`: CLI demo runner.

## Quick Start

```bash
moon test
moon run cmd/main
```
