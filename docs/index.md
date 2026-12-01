# network-incomp

network-incomp contains MATLAB solvers for a BGK kinetic model on networks in the diffusive scaling, and solvers for the macroscopic limit equations on the same networks. The macroscopic coupling conditions at the junctions are derived from the kinetic coupling conditions through half-space (boundary-layer) problems.

## What the repository provides

A network is a set of edges joined at nodes. Every edge is the interval `[0, 1]`. On each edge the code solves either the kinetic equation or its diffusion limit. Conditions at the nodes couple the edges. The networks are predefined examples, numbered 0 to 5, in `scr/setup_network_topology.m`.

The repository has three solvers in `scr/`:

| Solver | Model | Node coupling | Supported examples |
| --- | --- | --- | --- |
| `kinetic_net_non` | Scaled kinetic BGK equation for the perturbation `f` of `F = M + epsilon*f` | Kinetic transmission of the distributions at the nodes | 0 to 5 |
| `global_netnondc_hf` | Convection-diffusion equation for `z = p - a^2*rho` (diffusion limit) | Half-range moments (0th, 1st, 2nd) of the incoming distributions, via `couplinghf` | example > 0 |
| `global_netnondc_m` | Convection-diffusion equation for `z = p - a^2*rho` (diffusion limit) | Maxwellian node conditions from the 1st and 2nd half-range moments, via `couplingm` | example > 0 |

### Kinetic reference solver

`kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)` solves

```text
df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
```

on every edge, with kinetic coupling conditions at the nodes. It is the reference for the two diffusion-limit solvers. The solver is deliberately naive so that its reference values are accurate. It uses explicit upwind transport with a time step proportional to `epsilon*dx` on a full velocity grid, so it is slow for small `epsilon`. The source notes that a faster approximation is work in progress.

### Diffusion-limit solvers

`global_netnondc_hf(example, tau, t_end, nx_inner, nv)` and `global_netnondc_m(example, tau, t_end, nx_inner, nv)` solve the convection-diffusion equation for `z = p - a^2*rho` on every edge. Optimized Robin transmission conditions couple the edges at the nodes. A Schwarz domain-decomposition iteration solves the coupled problem. The two solvers differ in how they obtain the coupling data at the nodes:

- `global_netnondc_hf` uses the 0th, 1st and 2nd half-range velocity moments of the kinetic boundary distributions (`couplinghf`).
- `global_netnondc_m` uses Maxwellian node conditions built from the 1st and 2nd half-range moments (`couplingm`).

Both solvers support only networks with `example > 0`, which are junctions of three edges.

### How the parts fit together

```mermaid
graph TD
    T[setup_network_topology] --> K[kinetic_net_non]
    T --> HF[global_netnondc_hf]
    T --> M[global_netnondc_m]
    CHF[couplinghf] --> K
    CHF --> HF
    CM[couplingm] --> M
    K --> OK[Data/non_kinex....mat]
    HF --> OHF[Data/min_non_hfex...testB.mat]
    M --> OM[Data/min_non_mex....mat]
```

The kinetic solver also calls `couplinghf` to build a well-prepared initial condition. Each solver writes its results as a `.mat` file in `Data/`. You can then compare the kinetic moments with the macroscopic solution.

## Where to go next

- [Getting started](getting-started/index.md): requirements and setup.
- [First run](getting-started/first-run.md): run a macroscopic solver and the kinetic reference on a single junction.
- [Concepts](concepts/index.md): the kinetic model, the network representation, the coupling conditions and the diffusion-limit solver.
- [Running the solvers](usage/index.md): which solver to use, how to compare results, and how to add a network.
- [Reference](reference/index.md): function signatures, network examples and output files.
- [Troubleshooting](troubleshooting.md): common errors and warnings.

## Citation

The software has the DOI [10.5281/zenodo.24685121](https://doi.org/10.5281/zenodo.24685121). Citation metadata is in `CITATION.cff`. See [Citation, license and AI declarations](about/citation-and-license.md) for details and the MIT license.
