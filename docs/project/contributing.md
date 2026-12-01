# Contributing, licence and citation

This page describes the checks that GitHub workflows run on every change to network-incomp, how to cite the software, and the licence it is released under.

## Checks on pull requests and pushes

Each workflow in `.github/workflows/` calls a shared workflow from the `industrial-math/.github` repository. They run automatically. You can also start most of them by hand from the Actions tab, because they declare `workflow_dispatch`.

| Workflow | File | What it checks or does | When it runs |
|---|---|---|---|
| REUSE | `reuse.yml` | Every file has copyright and licence information | Push to `main`, pull requests, merge queue, manual |
| File-signoff | `file-signoff.yml` | Every file, and with `[history]` every line, has an AI declaration in `SIGNOFF.toml`. On pushes to `main`, it also publishes the file badges | Push to `main`, pull requests, merge queue, manual |
| PR-signoff | `pr-signoff.yml` | The AI declaration ticked in the pull request template | Pull requests into `main` (opened, edited, synchronize, reopened, ready for review) |
| Signoff-Badges | `signoff-badges.yml` | Summarises the AI declarations of merged pull requests as README badges | Push to `main`, manual |
| Citation | `citation.yml` | `CITATION.cff` is valid against the Citation File Format schema | Push to `main` or pull requests that change `CITATION.cff`, manual |
| Zensical docs | `zensical-docs.yml` | Builds the documentation site and publishes it on GitHub Pages | Pull requests that touch `docs/**`, `zensical.toml` or the workflow. Every push to `main`. Manual |

### Licence information (REUSE)

The repository follows the [REUSE](https://reuse.software) convention. The licence text is stored in `LICENSES/MIT.txt`.

Files that cannot carry an SPDX header are covered by `REUSE.toml`. Its single annotation matches every path (`**`):

```toml
[[annotations]]
path = "**"
SPDX-FileCopyrightText = "2026 Industrial Mathematics Group"
SPDX-License-Identifier = "MIT"
```

Because the annotation matches every path, new files are covered automatically. To run the same check locally:

```bash
pipx run reuse lint
```

### AI declarations (aisignoff)

`SIGNOFF.toml` records three declarations for each file:

- how the file was generated (`AI-Generation`, levels G0–G3)
- the human review (`Human-Review`, H0–H3)
- the AI review (`AI-Review`, A0–A3)

Annotations are matched by path. When several annotations match a file, the last one wins.

The current declarations are:

| Path | AI-Generation | Human-Review | AI-Review | Assisted-by | Reviewed-by |
|---|---|---|---|---|---|
| `**` (default) | G1 | H2 | A0 | Gemini 3.1 Pro | Simone Neifeld |
| `scr/couplinghf.m`, `scr/couplingm.m` | G0 | H2 | A0 | – | Simone Neifeld |
| `scr/setup_network_topology.m` | G0 | H2 | A0 | – | Simone Neifeld |

The G0 entries match the header comments of these three files, which state that the code was written without any help of AI. The headers of the solver files state that AI was used to improve efficiency and to write documentation and comments.

Line-level tracking is turned on in the `[history]` section:

```toml
[history]
enabled = true
default-branch = "main"
merge-method = "merge"
undeclared = "baseline"
```

If you add a file, or change one in a way that alters its declaration, add or edit an annotation in `SIGNOFF.toml`. To check the file locally:

```bash
aisignoff lint
```

Pull requests into `main` must also tick an AI declaration in the pull request template. The PR-signoff workflow checks this declaration whenever the pull request is opened, edited or updated.

### Citation file

`CITATION.cff` drives GitHub's "Cite this repository" button and the Zenodo record. The Citation workflow validates the file whenever it changes. If you edit it, keep it valid against the Citation File Format schema (`cff-version: 1.2.0`).

## Documentation site

The site is built with [Zensical](https://zensical.org) from the Markdown files in `docs/`. The navigation and theme are set in `zensical.toml`.

To preview the site locally:

```bash
pip install zensical && zensical serve
```

The preview is served on `http://localhost:8000`.

To build the static site into `site/`:

```bash
zensical build --clean
```

On pull requests, the Zensical docs workflow builds the site only when the pull request touches `docs/**`, `zensical.toml` or the workflow file. On every push to `main`, the workflow builds the site and deploys it to GitHub Pages.

Because the repository has a `SIGNOFF.toml`, the published site also includes aisignoff's folder report under `signoff/`. The `site_url` in `zensical.toml` is `https://www.industrial-mathematics.org/network-incomp/`.

!!! note
    GitHub Pages deployment needs a one-time setting in the repository: Settings → Pages → Source: "GitHub Actions".

## How to cite

The software is archived on Zenodo with DOI [10.5281/zenodo.24685121](https://doi.org/10.5281/zenodo.24685121). The DOI badge on the README links to this record.

The citation metadata in `CITATION.cff` is:

```yaml
cff-version: 1.2.0
message: "If you use this software, please cite it as below."
type: software
title: "network-incomp"
authors:
  - family-names: "Neifeld"
    given-names: "Simone"
    orcid: "https://orcid.org/0009-0006-4347-7003"
repository-code: "https://github.com/industrial-math/network-incomp"
```

There are two ways to get a citation:

- Use GitHub's "Cite this repository" button on the repository page.
- Cite it by hand, for example:

> Neifeld, S. *network-incomp*. https://github.com/industrial-math/network-incomp. DOI: 10.5281/zenodo.24685121.

## Licence

network-incomp is released under the MIT License. The full text is in `LICENSES/MIT.txt`.

According to `REUSE.toml`, the copyright holder is the Industrial Mathematics Group (2026). The licence covers every file in the repository.
