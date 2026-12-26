# fpm-cache

[fpm](https://fpm.fortran-lang.org) plugin that builds fpm projects through
[fortcache](https://github.com/lazy-fortran/fortcache), a compiler cache for
Fortran. After `fpm clean`, a branch switch or in another checkout, every
compilation whose inputs fortcache has seen is restored instead of compiled.

```sh
# install fortcache first, then in this repository:
fpm install
fpm cache build            # any fpm build options
fpm cache test | run | install
fpm cache stats | clear
```

fpm runs an executable `fpm-<name>` on `PATH` for `fpm <name>`. `fpm cache
<command>` runs `fpm <command>` with `--compiler` pointing at a fortcache link
that keeps the compiler's name (`gfortran`), so fpm chooses the same compiler
family and flags. The compiler is taken from `--compiler`, then `FPM_FC`, then
`gfortran`. fpm still decides which objects to rebuild.
Design and stages: [PLAN.md](PLAN.md).

## Test

```sh
fpm install --prefix /tmp/fc        # here and in fortcache
FPM_CACHE_BIN=/tmp/fc/bin fpm test
```

MIT licensed.
