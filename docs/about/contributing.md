# Contributing, licence and citation

This page covers the licence of network-incomp, how to cite it, the AI declarations the repository keeps for its files and pull requests, the checks that run on GitHub, and how to build this documentation locally.

## Licence

network-incomp is released under the MIT licence. The licence text is in `LICENSES/MIT.txt`.

Copyright and licence information follows the [REUSE](https://reuse.software) convention. The MATLAB files carry no SPDX headers. Instead, `REUSE.toml` assigns copyright and licence to every file in the repository:

```toml
[[annotations]]
path = "**"
SPDX-FileCopyrightText = "2026 Industrial Mathematics Group"
SPDX-License-Identifier = "MIT"
```

To check REUSE compliance locally:

```bash
pipx run reuse lint
```

## How to cite

If you use this software, cite it as described in `CITATION.cff`. This file uses the [Citation File Format](https://citation-file-format.github.io), version 1.2.0. GitHub reads it for its "Cite this repository" entry, and Zenodo reads it as well.

| Field | Value |
|---|---|
| Title | network-incomp |
| Type | software |
| Author | Simone Neifeld ([ORCID 0009-0006-4347-7003](https://orcid.org/0009-0006-4347-7003)) |
| Repository | <https://github.com/industrial-math/network-incomp> |
| DOI (Zenodo) | [10.5281/zenodo.24685121](https://doi.org/10.5281/zenodo.24685121) |

The DOI comes from the badge in `README.md`.

## AI declarations

The repository records how AI was involved in each file. These declarations live in `SIGNOFF.toml` and are checked with [aisignoff](#ci-workflows). To check them locally:

```bash
aisignoff lint
```

### Per-file levels

Each annotation in `SIGNOFF.toml` assigns three levels to a set of paths:

AI-Generation
:   Level G0 to G3.

Human-Review
:   Level H0 to H3.

AI-Review
:   Level A0 to A3.

An annotation can also name the tools in `Assisted-by` and the reviewers in `Reviewed-by`. When several annotations match a file, the **last** matching annotation wins.

The current declarations are:

| Paths | AI-Generation | Human-Review | AI-Review | Assisted-by | Reviewed-by |
|---|---|---|---|---|---|
| `**` (all files, default) | G1 | H2 | A0 | Gemini 3.1 Pro | Simone Neifeld |
| `scr/couplinghf.m`, `scr/couplingm.m` | G0 | H2 | A0 | — | Simone Neifeld |
| `scr/setup_network_topology.m` | G0 | H2 | A0 | — | Simone Neifeld |

The header comments of the MATLAB files state the same thing in words. `couplinghf.m`, `couplingm.m` and `setup_network_topology.m` say they were written without any help of AI. The three solvers `kinetic_net_non.m`, `global_netnondc_hf.m` and `global_netnondc_m.m` say they were written by Simone Neifeld and that AI was used to improve efficiency and to write documentation and comments. `ex0_netnondc_hf.m` says it was written by Simone Neifeld and that AI was used to fix errors and to write documentation and comments. It has no annotation of its own, so it falls under the default `**` annotation (G1/H2/A0).

### History tracking

`SIGNOFF.toml` enables line-level history:

```toml
[history]
enabled = true
default-branch = "main"
merge-method = "merge"
undeclared = "baseline"
```

With `[history]` enabled, the file-signoff check requires that every line is declared, not only every file.

### Pull request declaration

Each pull request into `main` carries an AI declaration, ticked in the pull request template. The PR-signoff workflow checks this declaration when a pull request is opened, edited, synchronized, reopened or marked ready for review. After merge, the Signoff-Badges workflow summarises the declarations of the merged pull requests as badges in the README.

## CI workflows

All workflows are in `.github/workflows/`. Each one calls a shared reusable workflow from `industrial-math/.github`.

| Workflow | File | What it checks or does | Runs on |
|---|---|---|---|
| Citation | `citation.yml` | Validates `CITATION.cff` against the Citation File Format schema. | Push to `main` and pull requests that change `CITATION.cff`; manual |
| File-signoff | `file-signoff.yml` | Checks with aisignoff that every file is declared in `SIGNOFF.toml` (every line, since `[history]` is enabled). On pushes to `main`, it publishes the file badges to a badges branch. | Push to `main`, pull requests, merge queue; manual |
| PR-signoff | `pr-signoff.yml` | Checks the AI declaration ticked in the pull request template. | Pull requests into `main` (`pull_request_target`) |
| REUSE | `reuse.yml` | Checks that every file has copyright and licence information (`REUSE.toml`, SPDX headers, `LICENSES/`). | Push to `main`, pull requests, merge queue; manual |
| Signoff-Badges | `signoff-badges.yml` | Summarises the AI declarations of pull requests merged into `main` as README badges. | Push to `main`; manual |
| Zensical docs | `zensical-docs.yml` | Builds the documentation site from `docs/` and `zensical.toml`. On `main`, it publishes the site on GitHub Pages, including the aisignoff folder report at `<site>/signoff/`. | Every push to `main`; pull requests that change `docs/**`, `zensical.toml` or the workflow itself; manual |

"Manual" means the workflow has a `workflow_dispatch` trigger, so you can start it from the Actions tab.

!!! note
    The Zensical docs workflow runs on every push to `main`, not only on documentation changes. This keeps the signoff report on the site up to date.

## Building the documentation locally

This site is built with [Zensical](https://zensical.org) from the Markdown files in `docs/`. The page navigation is defined by the `nav` list in `zensical.toml`.

Install Zensical and start a live preview from the repository root:

```bash
pip install zensical
zensical serve
```

The preview is served at <http://localhost:8000>.

To build the static site into `site/`:

```bash
zensical build --clean
```

When you add a page, place the Markdown file under `docs/` and add an entry for it to `nav` in `zensical.toml`.
