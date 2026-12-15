# Kinetic and Macroscopic Models on Networks
[![DOI](https://zenodo.org/badge/github/1425713430.svg)](https://doi.org/10.5281/zenodo.24685121)

MATLAB solvers for a BGK model on networks in the diffusive scaling, and for the macroscopic limit equations on the same networks. The macroscopic coupling conditions at the junctions are derived from the kinetic coupling conditions through half-space (boundary-layer) problems.

Full documentation: <https://www.industrial-mathematics.org/network-incomp/> (source in [`docs/`](docs/)).

## Models

A network is a set of edges joined at nodes (junctions). Every edge is parametrised on the interval [0, 1]. The repository solves two levels of description:

- **Kinetic level.** The scaled BGK equation for the perturbation `f` of the distribution `F = M + epsilon*f` on every edge, with kinetic coupling conditions at the nodes:

  ```text
  df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
  ```

- **Macroscopic level.** The diffusion limit: a convection-diffusion equation for `z = p - a^2*rho` on every edge, with `a = sqrt(3)`. The edges are coupled at the nodes by optimized Robin transmission conditions and solved with a Schwarz domain-decomposition iteration.

The kinetic solver gives reference values for the macroscopic solvers.

## Solvers

All code is in [`src/`](src/). Each solver is a MATLAB function without return value that writes its result as a `.mat` file to `Data/`.

| Function | Solves | Node coupling | Output file |
|---|---|---|---|
| `kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)` | Kinetic BGK model (reference) | Kinetic coupling conditions | `Data/non_kinex<...>.mat` |
| `global_netnondc_hf(example, tau, t_end, nx_inner, nv)` | Diffusion limit | Half-range moments of order 0, 1 and 2 (`couplinghf.m`) | `Data/min_non_hfex<...>.mat` |
| `global_netnondc_m(example, tau, t_end, nx_inner, nv)` | Diffusion limit | Maxwellian node conditions, half-range moments of order 1 and 2 (`couplingm.m`) | `Data/min_non_mex<...>.mat` |
| `ex0_netnondc_hf(tau, t_end, nx_inner, nv)` | Diffusion limit, example 0 only | `couplinghf.m` (case 0) | `Data/non_hfex0<...>.mat` |

- `nv` is optional in all solvers and defaults to 500 velocity cells on [-8, 8].
- `example` selects one of the six built-in networks (0 to 5) in `setup_network_topology.m`. `global_netnondc_hf` and `global_netnondc_m` accept only networks in which **every node has exactly three edges** (examples 1 to 5). They check this at the start and stop with an error otherwise. Example 0 (two edges at one node) is handled by `kinetic_net_non` and `ex0_netnondc_hf`.
- `kinetic_net_non` is deliberately simple, so that it gives accurate reference values. Its time step is proportional to `epsilon*dx`, so it is slow for small `epsilon`. It writes a checkpoint every 10 minutes of wall-clock time.

```text
src/
├── Data/                      # output folder (kept in git via a dummy file)
├── setup_network_topology.m   # built-in network examples
├── couplinghf.m               # node coupling, half-moment approximation
├── couplingm.m                # node coupling, Maxwellian node conditions
├── kinetic_net_non.m          # kinetic BGK reference solver
├── global_netnondc_hf.m       # macroscopic solver with couplinghf
├── global_netnondc_m.m        # macroscopic solver with couplingm
└── ex0_netnondc_hf.m          # macroscopic solver for example 0 with couplinghf
```

## Requirements

MATLAB R2019b or later (the functions use `arguments` blocks). Only core MATLAB functions are used; no toolboxes are needed.

## Quick start

Clone the repository and make `src/` the current MATLAB folder. The solvers save to `Data/` relative to the current folder and do not create it, so run them from `src/`:

```bash
git clone https://github.com/industrial-math/network-incomp.git
```

```matlab
cd network-incomp/src

example = 1; tau = 1; t_end = 0.5; nx_inner = 50; epsilon = 0.1;

global_netnondc_hf(example, tau, t_end, nx_inner)        % macroscopic, half-moment coupling
kinetic_net_non(example, epsilon, tau, t_end, nx_inner)  % kinetic reference (slower)

hf  = load("Data/min_non_hfex1t0.5tau1nx50nv500.mat");
kin = load("Data/non_kinex1t0.5eps0.1tau1nx50nv500.mat");

inner = 2:nx_inner+1;                 % rows without ghost cells
x = ((1:nx_inner) - 0.5) / nx_inner;  % cell midpoints on [0, 1]
plot(x, hf.rhoI(inner, :), '-', x, kin.rhoK(inner, :), '--')
```

The field arrays have `nx_inner + 2` rows (first and last row are ghost cells) and one column per edge. See [First run](docs/getting-started/first-run.md) for a full walkthrough and [Output files](docs/reference/output-files.md) for all stored variables.

## Documentation

- [Getting started](docs/getting-started/index.md) and [First run](docs/getting-started/first-run.md)
- Concepts: [model overview](docs/concepts/index.md), [network topology](docs/concepts/network-topology.md), [coupling conditions](docs/concepts/coupling-conditions.md), [Schwarz iteration and Robin parameters](docs/concepts/domain-decomposition.md), [kinetic reference solver](docs/concepts/kinetic-solver.md)
- Usage: [running the solvers](docs/usage/index.md), [kinetic_net_non](docs/usage/kinetic-net-non.md), [global_netnondc_hf](docs/usage/global-netnondc-hf.md), [global_netnondc_m](docs/usage/global-netnondc-m.md)
- Reference: [network examples](docs/reference/examples.md), [output files](docs/reference/output-files.md), [function reference](docs/reference/functions.md)
- [Adding a network](docs/extending/add-network.md) and [Troubleshooting](docs/troubleshooting.md)

To preview the documentation site locally: `pip install zensical && zensical serve`.

## Contributing and AI declarations

AI involvement is declared per file in [`SIGNOFF.toml`](SIGNOFF.toml) and checked with [aisignoff](https://github.com/industrial-math/aisignoff) (`aisignoff lint`). Each pull request into `main` carries an AI declaration with the level of human review, which the PR-signoff workflow checks. See [Contributing, licence and citation](docs/about/contributing.md) for the declaration levels and the CI workflows.

## Citation and licence

If you use this software, cite it with the metadata in [`CITATION.cff`](CITATION.cff) or the Zenodo DOI [10.5281/zenodo.24685121](https://doi.org/10.5281/zenodo.24685121).

Released under the [MIT licence](LICENSES/MIT.txt). Copyright 2026 Industrial Mathematics Group; licence information follows the [REUSE](https://reuse.software) convention (`REUSE.toml`).
