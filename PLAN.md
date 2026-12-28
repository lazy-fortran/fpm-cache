# fpm-cache plan

fpm-cache is an [fpm](https://fpm.fortran-lang.org) plugin that builds fpm
projects through [fortcache](https://github.com/lazy-fortran/fortcache), so a
clean build, a branch switch or a fresh checkout reuses earlier Fortran
compilations. fpm runs any executable `fpm-<name>` on `PATH` as `fpm <name>`
([plugins](https://fpm.fortran-lang.org/tutorial/plugins.html)), so no change to
fpm is needed.

## Use

```sh
fpm install                       # in this repository, with fortcache on PATH
fpm cache build [fpm build options]
fpm cache test  [fpm test options]
fpm cache run   [fpm run options]
fpm cache install [fpm install options]
fpm cache stats | clear
```

## Contract

`fpm cache <command> ...` runs `fpm <command> ... --compiler <dir>/<fc>`,
where `<fc>` is the compiler fpm would use (`--compiler`, else `FPM_FC`, else
`gfortran`) and `<dir>/<fc>` is a symbolic link to fortcache in a private
directory (`$FORTCACHE_DIR/bin`). The link keeps the compiler's name, so fpm
detects the same compiler family and chooses the same flags. Every other
argument, the exit status and fpm's output pass through unchanged.
`stats` and `clear` call `fortcache --stats` and `fortcache --clear`.

fpm decides itself which objects to rebuild. fpm-cache only makes each
compilation fpm starts cheaper when fortcache has seen the same inputs.

## Stages

1. The plugin for gfortran: build, test, run, install, stats, clear.
2. Acceptance on the fpm-dev `bigmod` benchmark and on json-fortran:
   `fpm clean` followed by `fpm cache build` hits for every object.
3. Use `fpm export --model` to pass each source's module inputs to fortcache,
   so fortcache does not scan `use` statements itself, if that measurably
   helps.

## Acceptance tests

- `fpm cache build` builds the same programs as `fpm build`, and the programs
  produce the same output.
- After `fpm clean`, a second `fpm cache build` compiles nothing (every
  compilation is a fortcache hit).
- Options, exit status and output of the wrapped fpm command pass through.
- Without fortcache on `PATH`, fpm-cache stops with a clear message.

## Non-goals

No build logic of its own. fo remains the fast path with its own dependency
graph, cache and test selection.

## Role in the stack

By the [architecture](https://github.com/lazy-fortran/.github/blob/main/ARCHITECTURE.md) this wrapper moves into [fortcache](https://github.com/lazy-fortran/fortcache) as a program and this repository then ends. The command `fpm cache` stays.
