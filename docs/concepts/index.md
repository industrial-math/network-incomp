# Model overview

network-incomp solves a kinetic BGK model on a network in the diffusive scaling, and the macroscopic equations obtained in the limit. This page outlines the model on each edge, the limit equation, and how the edges are coupled at the junctions.

## Networks

A network is a set of edges joined at nodes (junctions). Every edge is parametrised on the interval `[0, 1]`. Its end at `x = 0` or `x = 1` is either attached to a node or is an exterior end, where boundary data is prescribed. The built-in networks have two edges at one node (example 0) or junctions of three edges (examples 1 to 5). [Network topology](network-topology.md) explains how a network is described, and [Network examples](../reference/examples.md) lists the networks that come with the code.

## Kinetic model on an edge

The kinetic solver `kinetic_net_non` works with a distribution `F(x, v, t)` that is written as a perturbation of the standard Maxwellian:

```text
F = M + epsilon * f,      M(v) = exp(-v^2 / 2) / sqrt(2*pi)
```

On every edge, the perturbation `f` solves the scaled BGK equation

```text
df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
```

where:

`epsilon`
:   is the scaling parameter (Knudsen number).

`tau`
:   is the relaxation parameter.

`M[F]`
:   is the local Maxwellian of `F`. It is built from the density, velocity and temperature of the full distribution `F = M + epsilon*f`.

The solver stores velocity moments of the perturbation `f`:

| Variable | Moment of `f` |
|---|---|
| `rhoK` | `∫ f dv` |
| `uK` | `∫ v f dv` |
| `TK` | `∫ (v^2 - 1) f dv` |
| `pK` | `∫ v^2 f dv` |

Boundary and initial states are given as macroscopic values `(rho, u, p)`. They are turned into linearised kinetic distributions:

```text
(rho + v*u + 0.5*(v^2 - 1)*(p - rho)) * M(v)
```

At a node, the kinetic solver passes on the part of the distribution that leaves each edge into the node. The outgoing distributions are a fixed linear combination of the incoming ones:

- With two edges, there is full transmission.
- With three edges, the incoming distribution is split equally between the other two edges.

[Kinetic reference solver](kinetic-solver.md) describes the discretisation.

## Diffusion limit

The macroscopic solvers `global_netnondc_hf` and `global_netnondc_m` solve the diffusion limit of the kinetic model. In their headers it is called the diffusion limit of a linear kinetic model. The unknown on every edge is

```text
z = p - a^2 * rho,        a = sqrt(3)
```

The pressure `p` and velocity `u` are constant on each edge. They are computed once, from the coupling conditions at the nodes. `z` then solves a convection-diffusion equation on each edge. In the discretised form the code uses, this equation is

```text
dz/dt + u * dz/dx - tau * d^2z/dx^2 = 0
```

Here `tau` acts as the diffusion coefficient. After each time step the solvers recover the density from `rho = (p - z) / a^2`.

The solvers store the results as `rhoI`, `uI`, `pI` and `z`.

## Coupling at the junctions

The kinetic model has coupling conditions at the nodes, as described above. The macroscopic coupling conditions are derived from these kinetic conditions through half-space (boundary-layer) problems at the junctions.

In the code, the coupling data at the nodes is computed from half-range velocity moments of the kinetic boundary distributions. A linear system then gives the pressure, velocity and density on each edge. There are two variants:

| Variant | Function | Half-range moments used | Used by |
|---|---|---|---|
| Half-moment approximation | `couplinghf` | 0th, 1st and 2nd | `global_netnondc_hf`, `ex0_netnondc_hf`, and `kinetic_net_non` for its well-prepared initial condition |
| Maxwellian node conditions | `couplingm` | 1st and 2nd | `global_netnondc_m` |

In the time-dependent problem for `z`, the edges are coupled at the nodes by optimised Robin transmission conditions. The resulting system is solved with a Schwarz domain-decomposition iteration, so each edge can be solved on its own within one iteration step.

For the details, see:

- [Coupling conditions](coupling-conditions.md) for the linear systems.
- [Schwarz iteration and Robin parameters](domain-decomposition.md) for the time stepping and the optimisation of the Robin parameters.

## How the solvers relate

The kinetic solver is a reference for the two diffusion-limit solvers. All three use the same network definitions and the same boundary states. You can therefore run them on the same example and compare the density on each edge (`rhoK` against `rhoI`).

```mermaid
flowchart TD
    T[setup_network_topology<br/>network and boundary states] --> K[kinetic_net_non<br/>BGK model, parameter epsilon]
    T --> HF[global_netnondc_hf<br/>diffusion limit]
    T --> M[global_netnondc_m<br/>diffusion limit]
    T --> EX0[ex0_netnondc_hf<br/>diffusion limit, example 0]
    CHF[couplinghf<br/>half-moment approximation] --> HF
    CHF --> EX0
    CHF -->|well-prepared initial condition| K
    CM[couplingm<br/>Maxwellian node conditions] --> M
    K --> DK[Data/non_kinex...mat<br/>rhoK, uK, pK, TK]
    HF --> DHF[Data/min_non_hfex...testB.mat<br/>rhoI, uI, pI, z]
    M --> DM[Data/min_non_mex...mat<br/>rhoI, uI, pI, z]
    EX0 --> DEX0[Data/non_hfex0...mat<br/>rhoI, uI, pI, z]
    DK -.->|reference| DHF
    DK -.->|reference| DM
```

!!! note
    The macroscopic solvers support only networks with `example > 0`, which are junctions of three edges. The two-edge network `example = 0` is handled by `kinetic_net_non`, by `ex0_netnondc_hf` (diffusion limit), and by separate branches in the coupling functions.

To run the solvers, see [Running the solvers](../usage/index.md).
