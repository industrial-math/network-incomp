# Citation, license and AI declarations

This page explains how to cite network-incomp, which license covers the code, and how the repository records the use of AI for each file. It also lists the GitHub workflows that check this information.

## Citing network-incomp

The repository has a `CITATION.cff` file in the Citation File Format. GitHub uses it for the "Cite this repository" button on the repository page, and Zenodo uses it for the archived releases.

The file lists the following metadata:

| Field | Value |
| --- | --- |
| `title` | network-incomp |
| `type` | software |
| `authors` | Simone Neifeld (ORCID [0009-0006-4347-7003](https://orcid.org/0009-0006-4347-7003)) |
| `repository-code` | <https://github.com/industrial-math/network-incomp> |
| `message` | If you use this software, please cite it as below. |

The README shows a Zenodo DOI for the software: [10.5281/zenodo.24685121](https://doi.org/10.5281/zenodo.24685121). Include this DOI when you cite the software in a publication.

!!! note
    For a ready-made reference in a format such as BibTeX or APA, use "Cite this repository" on the GitHub page or the export options on the Zenodo record. Both formats are generated from the metadata above.

## License

network-incomp is released under the MIT License. The repository follows the [REUSE](https://reuse.software) convention for copyright and licence information:

- `REUSE.toml` applies to all files (`path = "**"`) and sets:
    - `SPDX-FileCopyrightText = "2026 Industrial Mathematics Group"`
    - `SPDX-License-Identifier = "MIT"`
- `LICENSES/MIT.txt` contains the full MIT License text.

`LICENSES/MIT.txt` is the generic template, so it contains the placeholder `<year> <copyright holders>`. The actual copyright holder and year come from `REUSE.toml`.

To check the licence information locally, run:

```bash
pipx run reuse lint
```

## AI declarations

`SIGNOFF.toml` declares, for each file, how much AI was used. It uses three scales:

AI-Generation (G0–G3)
:   How much of the file was generated with AI.

Human-Review (H0–H3)
:   The level of human review.

AI-Review (A0–A3)
:   The level of AI review.

The annotations are applied in order. If several annotations match a file, the last one wins. The repository uses the following declarations:

| Files | AI-Generation | Human-Review | AI-Review | Assisted-by | Reviewed-by |
| --- | --- | --- | --- | --- | --- |
| All files (`**`), unless a later entry matches | G1 | H2 | A0 | Gemini 3.1 Pro | Simone Neifeld |
| `scr/couplinghf.m`, `scr/couplingm.m` | G0 | H2 | A0 | none | Simone Neifeld |
| `scr/setup_network_topology.m` | G0 | H2 | A0 | none | Simone Neifeld |

The solvers therefore fall under the default G1 declaration:

- `scr/kinetic_net_non.m`
- `scr/global_netnondc_hf.m`
- `scr/global_netnondc_m.m`

The header comments of the source files say the same thing:

- The coupling routines and the topology setup say: "This code is written without any help of AI".
- The three solvers say: "This code was written by Simone Neifeld. AI was used to improve effiency and write doumentation and comments for the code."

`SIGNOFF.toml` also has a `[history]` section, with the following settings:

- `enabled = true`
- `default-branch = "main"`
- `merge-method = "merge"`
- `undeclared = "baseline"`

With history enabled, the declarations are checked line by line across the history of the default branch.

To check the declarations locally, run:

```bash
aisignoff lint
```

## GitHub workflows

All workflows call shared workflows from `industrial-math/.github`.

| Workflow | File | Runs on | What it does |
| --- | --- | --- | --- |
| Citation | `.github/workflows/citation.yml` | Pushes to `main` and pull requests that change `CITATION.cff`; manual runs | Checks `CITATION.cff` against the Citation File Format schema. |
| REUSE | `.github/workflows/reuse.yml` | Pushes to `main`, pull requests, merge queue; manual runs | Checks that every file has copyright and licence information. |
| File-signoff | `.github/workflows/file-signoff.yml` | Pushes to `main`, pull requests, merge queue; manual runs | Uses aisignoff to check that every file (and, with `[history]`, every line) is declared. On pushes to `main`, it publishes the file badges. |
| PR-signoff | `.github/workflows/pr-signoff.yml` | Pull requests into `main` | Checks the AI declaration ticked in the pull request template. |
| Signoff-Badges | `.github/workflows/signoff-badges.yml` | Pushes to `main`; manual runs | Summarises the AI declarations of merged pull requests as README badges. |
| Zensical docs | `.github/workflows/zensical-docs.yml` | Pushes to `main`; pull requests that change `docs/`, `zensical.toml` or the workflow; manual runs | Builds this documentation site and publishes it on GitHub Pages from `main`. Because `SIGNOFF.toml` exists, the site also includes the aisignoff folder report under `signoff/`. |
