# network-incomp

network-incomp contains MATLAB solvers for a BGK model on networks in the diffusive scaling, and for the macroscopic limit equations on the same networks. The macroscopic coupling conditions at the junctions are derived from the kinetic coupling conditions through half-space (boundary-layer) problems.

[![DOI](https://zenodo.org/badge/github/1425713430.svg)](https://doi.org/10.5281/zenodo.24685121)

## What the code does

A network is a set of edges, each the interval [0, 1], joined at nodes. On every edge the code solves one of two problems:

- the kinetic BGK equation for the perturbation `f` of the distribution `F = M + epsilon*f`. This is the reference solution for a given scaling parameter `epsilon`.
- its diffusion limit. This is a convection-diffusion equation for `z = p - a^2*rho`. The edges are coupled at the nodes by optimized Robin transmission conditions and solved with a Schwarz domain-decomposition iteration.

The node data for the macroscopic problem comes from half-range velocity moments of the kinetic boundary distributions. Two variants of these coupling conditions are implemented: a half-moment approximation and Maxwellian node conditions. You can compare both with the kinetic reference.

## Solver entry points

The solvers are MATLAB functions in `scr/`. Each one writes its results to a `.mat` file in `scr/Data/`.

| Function | Solves | Node coupling | Output file |
|---|---|---|---|
| `kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)` | Kinetic BGK model (reference solver) | Kinetic coupling conditions | `Data/non_kinex<...>.mat` |
| `global_netnondc_hf(example, tau, t_end, nx_inner, nv)` | Diffusion limit | Half-moment approximation (`couplinghf`) | `Data/min_non_hfex<...>testB.mat` |
| `global_netnondc_m(example, tau, t_end, nx_inner, nv)` | Diffusion limit | Maxwellian node conditions (`couplingm`) | `Data/min_non_mex<...>.mat` |

The argument `nv` is the number of velocity cells on [-8, 8]. It defaults to 500 in all three solvers. The argument `example` selects one of the built-in networks 0 to 5 defined in `setup_network_topology`. The two macroscopic solvers support only `example > 0`, which are the networks with junctions of three edges.

!!! note
    The kinetic solver is deliberately naive. It uses explicit upwind transport with a time step proportional to `epsilon*dx` on the full velocity grid, which gives accurate reference values. As a result it is slow for small `epsilon`.

## Where to go next

- [Getting started](getting-started/index.md): get the code, check the requirements and do a first run.
- [Concepts](concepts/index.md): the kinetic model, the macroscopic limit, the network description and the junction coupling conditions.
- [Reference](reference/index.md): every function, its arguments and the files it writes.

## Licence and citation

The code is released under the MIT licence. The licence text is in `LICENSES/MIT.txt`.

To cite the software, use the metadata in `CITATION.cff` or the Zenodo DOI shown in the badge above ([10.5281/zenodo.24685121](https://doi.org/10.5281/zenodo.24685121)). The author is Simone Neifeld. See [Contributing, licence and citation](project/contributing.md) for details.
