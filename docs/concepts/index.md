# Overview of the models

network-incomp solves two related problems on the same networks: a kinetic BGK model in the diffusive scaling, and the macroscopic equations obtained from it in the limit `epsilon -> 0`. This page shows how the parts fit together. The detailed pages linked below explain each part.

## Two levels of description

Each network consists of edges joined at nodes. Every edge is the interval `[0, 1]`. A network is either a single junction or a set of junctions connected by inner edges. See [Networks, edges and nodes](network-topology.md).

### Kinetic level

On each edge, the kinetic solver works with the perturbation `f` of a distribution function

```text
F = M + epsilon * f,      M(v) = exp(-v^2/2) / sqrt(2*pi)
```

and solves the scaled BGK equation

```text
df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
```

Here `M[F]` is the local Maxwellian of `F`, `epsilon` is the scaling parameter (Knudsen number) and `tau` is the relaxation parameter. At the nodes, the distributions leaving the edges are passed on to the other attached edges by kinetic coupling conditions. This solver is `kinetic_net_non`. It is written as a reference solver, so it is accurate but slow for small `epsilon`. See [Kinetic BGK model and reference solver](kinetic-model.md).

### Macroscopic level

As `epsilon` goes to zero, the kinetic model is replaced by its diffusion limit. On each edge, the macroscopic solvers compute a convection-diffusion equation for

```text
z = p - a^2 * rho,        a = sqrt(3)
```

with `tau` as the diffusion coefficient. The pressure and velocity are constant on each edge and come from the coupling step described below. The edges are coupled at the nodes by optimized Robin transmission conditions and solved with a Schwarz domain-decomposition iteration. This is done by `global_netnondc_hf` and `global_netnondc_m`. See [Macroscopic limit and Schwarz iteration](macroscopic-limit.md).

## From kinetic to macroscopic coupling conditions

The kinetic model has its coupling conditions at the nodes. The macroscopic equations also need conditions at the nodes. In this project they are derived from the kinetic conditions through half-space (boundary-layer) problems. The code uses the result of this derivation in the form of a linear system per network. Its inputs are half-range velocity moments of the kinetic distributions that enter each node.

There are two variants:

| Coupling function | Node conditions | Half-range moments used | Used by |
| --- | --- | --- | --- |
| `couplinghf` | half-moment approximation | 0th, 1st and 2nd | `global_netnondc_hf`, `kinetic_net_non` (initial condition) |
| `couplingm` | Maxwellian node conditions | 1st and 2nd | `global_netnondc_m` |

Both return one pressure, velocity and density value per edge. See [Junction coupling conditions](coupling-conditions.md).

## Workflow

All three solvers start the same way. They differ in what they do with the coupled state.

```mermaid
flowchart TD
    A["setup_network_topology(example)<br/>edges, nodes, pB, uB, rhoB"] --> B["Boundary distributions<br/>(rho + v*u + (v^2-1)/2*(p - rho)) * M"]
    B --> C["Half-range moments<br/>of the distributions entering each node"]
    C --> D1["couplinghf<br/>(0th, 1st, 2nd moments)"]
    C --> D2["couplingm<br/>(1st, 2nd moments)"]
    D1 --> K["kinetic_net_non<br/>kinetic reference solver"]
    D1 --> H["global_netnondc_hf<br/>macroscopic solver"]
    D2 --> M["global_netnondc_m<br/>macroscopic solver"]
    K --> O1["Data/non_kinex....mat<br/>rhoK, uK, pK, TK"]
    H --> O2["Data/min_non_hfex...testB.mat<br/>rhoI, uI, pI, z"]
    M --> O3["Data/min_non_mex....mat<br/>rhoI, uI, pI, z"]
```

1. `setup_network_topology` returns the network for the chosen example and the macroscopic boundary values `pB`, `uB` and `rhoB`. All edges start from `rho = 1`, `u = 0`, `p = 1`.
2. From these macroscopic values, each solver builds linearized kinetic boundary distributions on a velocity grid on `[-8, 8]`.
3. It integrates these distributions over the half of the velocity range that points into the node. This gives the half-range moments.
4. The coupling function turns the moments into a constant pressure, velocity and density per edge.
5. The solver uses this state:
    - `kinetic_net_non` uses the output of `couplinghf` only to build a well-prepared initial distribution. During the time loop, it couples the edges with its own kinetic node conditions.
    - `global_netnondc_hf` and `global_netnondc_m` use the coupled pressure and velocity as the constant coefficients of the convection-diffusion equation on each edge. They also use the coupled density for the Dirichlet values of `z` at the exterior edge ends.
6. Each solver saves its results to a `.mat` file in `Data/`. See [Output files](../reference/output-files.md).

!!! note "Network example 0"
    Example 0 (two edges at one node) has its own hard-coded coupling system. The macroscopic solvers support only examples greater than 0, which are junctions of three edges. Example 0 has its own solver, which is not part of this repository.

## Detailed pages

- [Networks, edges and nodes](network-topology.md): how networks are described and the built-in examples 0 to 5.
- [Kinetic BGK model and reference solver](kinetic-model.md): the BGK equation, its discretization and the kinetic node coupling.
- [Macroscopic limit and Schwarz iteration](macroscopic-limit.md): the convection-diffusion equation, Robin transmission conditions and the optimization of their parameters.
- [Junction coupling conditions](coupling-conditions.md): the linear systems solved by `couplinghf` and `couplingm`.

For exact signatures and arguments, see the [function reference](../reference/index.md).
