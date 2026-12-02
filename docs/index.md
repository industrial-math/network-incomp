# network-incomp

network-incomp contains MATLAB solvers for a BGK model on networks in the diffusive scaling, and for the macroscopic limit equations on the same networks. The macroscopic coupling conditions at the junctions come from the kinetic coupling conditions through half-space (boundary-layer) problems.

## What the repository contains

A network is a set of edges joined at nodes (junctions). Each edge is parametrised on the interval [0, 1]. The repository solves two levels of description on these networks:

Kinetic level
:   The scaled BGK equation for the perturbation `f` of the distribution `F = M + epsilon*f` on every edge, with kinetic coupling conditions at the nodes:

    ```text
    df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
    ```

Macroscopic level
:   The diffusion limit: a convection-diffusion equation for `z = p - a^2*rho` on every edge, with `a = sqrt(3)`. The edges are coupled at the nodes by optimized Robin transmission conditions and solved with a Schwarz domain-decomposition iteration.

The kinetic solver gives reference values. The macroscopic solvers compute the limit equations, so you can compare their results with the reference.

All code is in the `scr/` folder. Results are written as `.mat` files to `scr/Data/`.

## Entry-point functions

There are four solvers. Each one is a MATLAB function that you call with the network example and the numerical parameters.

| Function | Solves | Node coupling | Output file in `Data/` |
|---|---|---|---|
| `kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)` | Kinetic BGK model (reference) | Kinetic coupling conditions | `non_kinex<...>.mat` |
| `global_netnondc_hf(example, tau, t_end, nx_inner, nv)` | Diffusion limit | Half-range moments of order 0, 1 and 2 (`couplinghf.m`) | `min_non_hfex<...>testB.mat` |
| `global_netnondc_m(example, tau, t_end, nx_inner, nv)` | Diffusion limit | Maxwellian node conditions, half-range moments of order 1 and 2 (`couplingm.m`) | `min_non_mex<...>.mat` |
| `ex0_netnondc_hf(tau, t_end, nx_inner, nv)` | Diffusion limit, example 0 only | `couplinghf.m` (case 0) | `non_hfex0<...>.mat` |

In all four functions, `nv` is optional and defaults to 500 velocity cells on [-8, 8]. The `example` argument selects one of the built-in networks in `setup_network_topology.m`.

!!! note "Example 0 and the macroscopic solvers"
    `global_netnondc_hf` and `global_netnondc_m` support only `example > 0`. These are networks with junctions of three edges. Example 0 is a network with two edges and is handled by `kinetic_net_non` and by `ex0_netnondc_hf`.

!!! warning "Run time of the kinetic solver"
    `kinetic_net_non` is deliberately simple, so that it gives accurate reference values. It uses explicit upwind transport with a time step proportional to `epsilon*dx` and the full velocity grid. As a result, it is slow for small `epsilon`. It writes a checkpoint to its output file every 10 minutes of wall-clock time. The code announces a considerably faster approximation as work in progress.

## How the functions relate

```mermaid
flowchart TD
    topo["setup_network_topology(example)"]
    hf["couplinghf.m<br/>half-moment coupling"]
    m["couplingm.m<br/>Maxwellian coupling"]
    kin["kinetic_net_non<br/>kinetic reference"]
    ghf["global_netnondc_hf<br/>diffusion limit"]
    gm["global_netnondc_m<br/>diffusion limit"]
    ex0["ex0_netnondc_hf<br/>diffusion limit, example 0"]

    topo --> kin
    topo --> ghf
    topo --> gm
    topo --> ex0
    hf --> ghf
    m --> gm
    hf --> ex0
    hf -->|well-prepared initial condition| kin
    kin -.->|reference values| ghf
    kin -.->|reference values| gm
```

- All four solvers read the network structure and the boundary states from `setup_network_topology.m`.
- `global_netnondc_hf` computes the pressure and velocity on each edge from the nodal coupling in `couplinghf.m`.
- `global_netnondc_m` does the same with `couplingm.m`.
- `ex0_netnondc_hf` uses `couplinghf.m` with `example = 0`.
- `kinetic_net_non` also calls `couplinghf.m`. It uses the coupled state to build a well-prepared initial distribution.

## Where to go next

Getting started
:   [Requirements and setup](getting-started/index.md) and a [first run](getting-started/first-run.md) that compares a macroscopic solution with the kinetic reference.

Concepts
:   [Model overview](concepts/index.md), [network topology](concepts/network-topology.md), [coupling conditions](concepts/coupling-conditions.md), [Schwarz iteration and Robin parameters](concepts/domain-decomposition.md) and the [kinetic reference solver](concepts/kinetic-solver.md).

Usage
:   [Running the solvers](usage/index.md), with one page per solver: [kinetic_net_non](usage/kinetic-net-non.md), [global_netnondc_hf](usage/global-netnondc-hf.md) and [global_netnondc_m](usage/global-netnondc-m.md).

Reference
:   [Network examples](reference/examples.md), [output files](reference/output-files.md) and the [function reference](reference/functions.md).

Extending
:   [Adding a network](extending/add-network.md).

Help
:   [Troubleshooting](troubleshooting.md).

## Citation and licence

If you use this software, cite it with the metadata in `CITATION.cff`, or with the Zenodo DOI [10.5281/zenodo.24685121](https://doi.org/10.5281/zenodo.24685121). The code is released under the MIT licence. See [Contributing, licence and citation](about/contributing.md) for details.
