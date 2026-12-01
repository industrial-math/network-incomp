# Concepts overview

network-incomp models a gas on a network of edges joined at nodes on two levels. The first is a kinetic BGK model in the diffusive scaling. The second is its macroscopic diffusion limit, whose coupling conditions at the junctions are derived from the kinetic coupling conditions. This page explains how the parts fit together. The pages below go into detail.

## The modelling pipeline

The repository contains MATLAB solvers for two models on the same network:

1. **A kinetic BGK model on every edge.** At the nodes, the edges are joined by kinetic coupling conditions.
2. **The macroscopic limit equations on every edge.** At the nodes, the edges are joined by macroscopic coupling conditions.

The macroscopic coupling conditions are not set by hand. They come from the kinetic coupling conditions through half-space (boundary-layer) problems at the nodes. In the code, these problems are approximated with half-range velocity moments.

### Network

A network is a set of edges joined at nodes. Every edge is the interval [0, 1]. Each example network is defined in `setup_network_topology` by:

- the number of edges `nE` and nodes `nN`,
- a cell array `N` that lists, for each node, the attached edges, their orientation, and whether each edge is exterior or leads to another node,
- the boundary states `pB`, `uB` and `rhoB` at the exterior edge ends.

All three solvers start from this description. See [Network representation](network-topology.md).

### Kinetic BGK model and kinetic node coupling

`kinetic_net_non` solves the scaled BGK equation on every edge. The unknown is the perturbation `f` in the distribution `F = M + epsilon*f`:

```text
df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
```

Here `M` is the standard Maxwellian, `epsilon` is the scaling parameter (Knudsen number) and `tau` is the relaxation parameter.

At each node, the parts of the distribution that leave the edges into the node are redistributed onto the other edges by a transmission matrix:

- With two edges (example 0), transmission is full.
- With three edges, the incoming distribution is split equally between the two other edges.

This solver is the reference for the macroscopic solvers. See [Kinetic BGK model and node coupling](kinetic-model.md).

### Diffusion limit for z

In the diffusion limit, the solvers `global_netnondc_hf` and `global_netnondc_m` solve a convection-diffusion equation on every edge. The unknown is:

```text
z = p - a^2*rho,    a = sqrt(3)
```

where `tau` acts as the diffusion coefficient.

The solvers couple the edges at the nodes with optimized Robin transmission conditions. They solve the coupled problem with a Schwarz domain-decomposition iteration, so each edge is solved independently in every iteration. The density is then recovered as `rho = (p - z)/a^2`. See [Diffusion-limit solver and Schwarz iteration](diffusion-limit-solver.md).

### Macroscopic coupling conditions

The macroscopic solvers need the state at the nodes. They obtain it from half-range velocity moments of the linearized kinetic boundary distributions that enter each node. A linear system built from these moments and the kinetic coupling conditions is then solved, which gives a coupled pressure, velocity and density on every edge. There are two variants:

| Function | Moments used | Used by |
|---|---|---|
| `couplinghf` | 0th, 1st and 2nd half-range moments (half-moment approximation) | `global_netnondc_hf`, and `kinetic_net_non` for its well-prepared initial condition |
| `couplingm` | 1st and 2nd half-range moments (Maxwellian node conditions) | `global_netnondc_m` |

The coupled pressure and velocity are constant per edge in the macroscopic solvers. The coupled density sets the Dirichlet value of `z` at the exterior edge ends. See [Macroscopic coupling conditions](coupling-conditions.md).

## How the functions connect

```mermaid
flowchart TD
    topo["setup_network_topology(example)<br/>nE, nN, N, pB, uB, rhoB"]
    hf["couplinghf<br/>half-moment coupling"]
    m["couplingm<br/>Maxwellian coupling"]
    kin["kinetic_net_non<br/>kinetic BGK reference"]
    ghf["global_netnondc_hf<br/>diffusion limit"]
    gm["global_netnondc_m<br/>diffusion limit"]
    out[("Data/*.mat")]

    topo --> kin
    topo --> ghf
    topo --> gm
    hf -->|well-prepared initial state| kin
    hf -->|coupled p, u, rho| ghf
    m -->|coupled p, u, rho| gm
    kin --> out
    ghf --> out
    gm --> out
```

!!! note
    The macroscopic solvers `global_netnondc_hf` and `global_netnondc_m` support only `example > 0`, which are networks with junctions of three edges. The two-edge example 0 is covered by `kinetic_net_non` and by special branches in `couplinghf` and `couplingm`.

## Where to go next

- [Network representation](network-topology.md): how edges, nodes and boundary states are encoded.
- [Kinetic BGK model and node coupling](kinetic-model.md): the reference solver and its numerical scheme.
- [Macroscopic coupling conditions](coupling-conditions.md): the linear systems in `couplinghf` and `couplingm`.
- [Diffusion-limit solver and Schwarz iteration](diffusion-limit-solver.md): Robin conditions, parameter optimization and the Schwarz iteration.
- [Comparing kinetic and macroscopic results](../usage/comparing-results.md): checking the diffusion limit against the kinetic reference.
