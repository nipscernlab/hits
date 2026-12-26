# Releases

A release of HITS is a version of the product: the RTL, the examples and the
manual of that version, published together. A release does not go out without
its manual.

## Versions

Versions follow [Semantic Versioning](https://semver.org/): a change that alters
the output of an existing build, or removes an option, increases the major
number; a new option that leaves every existing build as it was increases the
minor number; a fix that changes no output increases the patch number. The
version is in the file `VERSION` at the root, which this manual reads. Releases
are made from `main`, which carries the next version with the suffix `-dev`; a
branch `release/<major>.x` is opened only if an older major version needs a fix.

Table 1 shows the releases planned so far.

Table 1: releases of HITS.

| Version | What it is | Source |
|---|---|---|
| 1.0.0 | the first release: the HITS of the revised paper, with the phase of the pulse | `main`, on the same commit as the tag `paper-jsen-2026-r1` |
| 1.1.0 | the CR-RC^n and LAr shapers, with the phase of the pulse; the FENICS files without the number of the study (`MEM_PH_FENICS`, with `MEM_PH_F34` still accepted); the PZC of the board with the ARM with the zero on the FENICS pole and the fractional pedestal | `main` |
| 1.1.1 | the board with the ARM starts with pedestal 146 and occupancy 127 before the ARM writes (it started with pedestal 511); `rtl/` is the one of 1.1.0 | `main` |

The tag `abandoned-release-2.x` is not a release: it keeps a version 2 that was planned in October 2026 and
abandoned before any release, when the plan became a single line of versions.

The versions of the papers are kept by their tags, not as releases:
`paper-jsen-2026` is the code of the submitted paper and `paper-jsen-2026-r1`
the code of the revision ([Papers](../guide/papers.md)).

The release `linux-image-v1` is not a version of HITS: it holds the operating
system image of the board with the ARM processor. Neither are the pre-releases
`board-bitstream-v<n>`: each holds the `.rbf`, the `.sof` and the `stp1.stp` of
that board compiled with Quartus 23.1std.1 from the commit of its tag, with
their hashes, so that the board can be tested without compiling
(`projects/de10_nano_arm/README.md`). CI has no Quartus, so after a change to
`projects/de10_nano_arm/hardware/` or to the RTL the board uses, the last
pre-release no longer matches `main`; the next one is compiled from `main` when
the board needs it. The first,
`board-bitstream-v1`, is from commit `ef32eec`. A pre-release becomes a release
once a capture on the board equals the simulation (Step 12 of that README).

## What a release contains

- `hits-rtl-<version>.zip`: `rtl/`, the examples (`projects/aurora/`,
  `projects/de10_nano/`, `projects/zybo/` and the testbench
  `verification/testbenches/hits_tb.v`),
  `VERSION`, `LICENSE` and `README.md`;
- `hits-docs-<version>.zip`: this manual in HTML, for reading offline;
- the manual published at `nipscern.com/library/hits`.

## The checks before a release

A release is made by pushing a tag `v<version>`. The release workflow then
checks, and stops at the first failure:

1. the tag equals the content of `VERSION`;
2. the tagged commit is on `main`;
3. the regression passes, every build identical to its golden, and so does the
   simulation of the menu of the DE2-115;
4. the manual builds with every warning treated as an error (a broken link or a
   page outside the table of contents stops it).

Only then does it build the two archives and publish the manual, and once the
manual is up it creates the release with them. A tag with a hyphen, such as
`v1.0.0-rc1`, gives a pre-release. Keeping the manual correct is part of every change, not of
the release: a change that makes a sentence of this manual untrue fixes the
sentence in the same commit. The manual is built in CI on every push for that
reason.
