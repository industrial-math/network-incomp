# Coupling conditions

At every junction the edge solutions have to be connected. This page covers the two macroscopic coupling variants in `couplinghf.m` and `couplingm.m`, which turn kinetic boundary data into constant pressure, velocity and density values per edge. It also covers the kinetic node rule used by the reference solver `kinetic_net_non.m`.

## Overview

The macroscopic coupling conditions are derived from the kinetic coupling conditions through half-space (boundary-layer) problems. In the code this produces one global linear system per network. Its right-hand side contains half-range velocity moments of the kinetic boundary data. Its solution gives three values per edge:

`S`
:   pressure on the edge. The solvers store it as `p_coup` and use it as the constant pressure `pI`.

`q`
:   velocity on the edge. The solvers store it as `u_coup` and use it as the constant velocity `uI`.

`rho`
:   density. The macroscopic solvers use it only at exterior edge ends, to set the Dirichlet value `z = p - a^2 * rho_coup` (see [Schwarz iteration and Robin parameters](domain-decomposition.md)).

Each value is returned as a row vector with one entry per edge.

```mermaid
flowchart LR
    A["Boundary states<br/>pB, uB, rhoB"] --> B["Linearised kinetic<br/>boundary distributions<br/>BC_L, BC_R"]
    B --> C["Half-range moments g"]
    C --> D{"Coupling function"}
    D -->|"global_netnondc_hf<br/>kinetic_net_non<br/>ex0_netnondc_hf"| E["couplinghf"]
    D -->|"global_netnondc_m"| F["couplingm"]
    E --> G["S, q, rho per edge"]
    F --> G
```

Both functions have the same signature:

```matlab
[S, q, rho] = couplinghf(example, g, nE, nN, N)
[S, q, rho] = couplingm(example, g, nE, nN, N)
```

`nE`, `nN` and `N` describe the network (see [Network topology](network-topology.md)). `g` holds the half-range moments, with one column per edge.

## Input moments `g`

The calling solver computes `g` from the linearised kinetic boundary distributions `BC_L` (end `x = 0`) and `BC_R` (end `x = 1`) on the velocity grid. Which half-range is used depends on the edge orientation at the node:

| `N{iN}.sign(ie)` | Distribution | Velocities |
|---|---|---|
| `-1` (edge ends at the node, `x = 1`) | `BC_L` | `v > 0` |
| `+1` (edge starts at the node, `x = 0`) | `BC_R` | `v < 0` |

For these velocities the solver forms the moments `rho1 = ∫ f dv`, `u1 = ∫ v f dv` and `p1 = ∫ v² f dv`. The two variants need different moments:

| Function | `g` | Used by |
|---|---|---|
| `couplinghf` | `[rho1; u1; p1]` (0th, 1st, 2nd moment) | `global_netnondc_hf`, `kinetic_net_non`, `ex0_netnondc_hf` |
| `couplingm` | `[u1; p1]` (1st, 2nd moment) | `global_netnondc_m` |

Only the columns of `g` that belong to exterior edge ends (`ad == 0`) enter the right-hand side.

## Structure of the linear system

In both variants the unknown vector `m` is ordered in blocks of length `nE`:

| Block | `couplinghf` | `couplingm` |
|---|---|---|
| `m(1:nE)` | `S` | `S` |
| `m(nE+1:2*nE)` | `q` | `q` |
| `m(2*nE+1:3*nE)` | `rho` | `rho` |
| `m(3*nE+1:4*nE)` | auxiliary unknown (not returned) | — |
| System size | `4*nE` | `3*nE` |

The rows come in three groups: node equations, equations for exterior edge ends, and dummy equations for inner edges.

### Node equations

Each node `iN` contributes three rows. Write `s_i = N{iN}.sign(i)` for the three edges attached to the node. The rows then express:

```text
s_1 q_1 + s_2 q_2 + s_3 q_3 = 0
S_1 + del1 s_1 q_1 = S_2 + del1 s_2 q_2
S_2 + del1 s_2 q_2 = S_3 + del1 s_3 q_3
```

The oriented velocities sum to zero at the node, and the quantity `S + del1 * sign * q` is the same on all attached edges. The two variants differ only in the constant `del1`:

| Function | `del1` |
|---|---|
| `couplinghf` | `0.528767` |
| `couplingm` | `4/(3*sqrt(2*pi))` |

!!! warning "Three edges per node"
    The node equations are assembled with a `switch` over the local edge position `ie = 1, 2, 3`. Nodes in the general branch must therefore have exactly three attached edges. Two-edge junctions are only handled by the separate `example == 0` branch (see below).

### Exterior edge ends

Every edge end with `ad == 0` adds equations that link the edge values to the moments in `g`. These are the half-moment approximation of the boundary-layer problem. A counter `k` runs over the exterior ends in the order in which they appear in `N`.

=== "couplinghf"

    Three rows per exterior end, with right-hand side `g(:, IE) = [rho1; u1; p1]`. They use the boundary-layer constants

    ```text
    alpha  = (5π - 16) / (sqrt(2π) (π - 3))
    beta   = (3π - 10) / (π - 3)
    gamma  = (3π - 8)  / (sqrt(2π) (π - 3))
    lambda = sqrt(alpha + 2 gamma) / ((2π)^(1/4) alpha)
    ```

    and involve the auxiliary unknown (written `X` below).

    ??? note "Coefficients"
        For an edge that ends at the node (`sign = -1`):

        | Row (moment) | `S` | `q` | `rho` | `X` |
        |---|---|---|---|---|
        | `rho1` | 0 | `1/sqrt(2π)` | `1/2` | `((gamma*beta - alpha)/(alpha*gamma) - lambda)/2` |
        | `u1` | `1/(2 sqrt(2π))` | `1/2` | `1/(2 sqrt(2π))` | `1/2` |
        | `p1` | `1/2` | `2/sqrt(2π)` | 0 | `-lambda*alpha/(2*gamma)` |

        For an edge that starts at the node (`sign = +1`), the coefficients `1/sqrt(2π)`, `1/(2 sqrt(2π))`, `2/sqrt(2π)` and the `X` coefficient `1/2` in the `u1` row change sign. All other entries stay the same.

=== "couplingm"

    Two rows per exterior end, with right-hand side `g(:, IE) = [u1; p1]`. There is no auxiliary unknown and no 0th-moment equation.

    ??? note "Coefficients"
        For an edge that ends at the node (`sign = -1`):

        | Row (moment) | `S` | `q` | `rho` |
        |---|---|---|---|
        | `u1` | `1/(2 sqrt(2π))` | `1/2` | `1/(2 sqrt(2π))` |
        | `p1` | `1/2` | `2/sqrt(2π)` | 0 |

        For `sign = +1`, the coefficients `1/(2 sqrt(2π))` and `2/sqrt(2π)` change sign.

### Dummy equations for inner edges

An inner edge (`ad > 0`) connects two nodes and has no kinetic boundary data. To keep the matrix regular, the code adds equations with a zero right-hand side for each inner edge. They are added only once per edge, at the node with the smaller index (`aD > iN`), and are placed from the end of the matrix:

- `couplinghf`: two rows, `rho = 0` and `X = 0`.
- `couplingm`: one row, `rho = 0`.

The returned `rho` is therefore zero on inner edges. The macroscopic solvers only read `rho` at exterior ends.

The row count works out as follows:

- `couplinghf`: `3*nN + 3*(exterior ends) + 2*(inner edges) = 4*nE`
- `couplingm`: `3*nN + 2*(exterior ends) + 1*(inner edges) = 3*nE`

These counts only match if every node has exactly three edges and the `ad` entries of the network are consistent (see [Adding a network](../extending/add-network.md)). Both coupling functions check the count before solving and stop with an error (`rowCount`) if it does not match. They warn (`illConditioned`) if the matrix is close to singular.

### Solving

In the general branch, `couplinghf` solves the system with `A \ b` and `couplingm` uses `linsolve(A, b)`. Both then return `S = m(1:nE)'`, `q = m(nE+1:2*nE)'` and `rho = m(2*nE+1:3*nE)'`.

## The two-edge case (`example == 0`)

Example 0 has two edges that both start at a single node (see [Network examples](../reference/examples.md)). It is handled by a separate, hard-coded 8×8 system. This branch is identical in `couplinghf.m` and `couplingm.m`:

- `del1 = 4/sqrt(2*pi)`.
- Rows 1–3 and 4–6 are the three half-moment equations of `couplinghf` for edge 1 and edge 2, each with `sign = +1`. Their right-hand sides are `g(:,1)` and `g(:,2)`.
- Row 7: `q_1 + q_2 = 0`.
- Row 8: `S_1 - S_2 + del1 (q_1 + q_2) = 0`.
- The system is solved with `linsolve`.

This branch reads three rows from `g`, so it expects the `[rho1; u1; p1]` layout. It is called through `couplinghf` by `kinetic_net_non` and `ex0_netnondc_hf`. `global_netnondc_hf` and `global_netnondc_m` require exactly three edges per node and stop with an error for example 0.

## Kinetic node rule

The reference solver `kinetic_net_non.m` does not use the macroscopic conditions to couple the edges. It calls `couplinghf` only to build a well-prepared initial distribution from the returned pressure and velocity (see [Kinetic reference solver](kinetic-solver.md)).

At the nodes, the reference solver redistributes the kinetic distributions directly in every time step. The rule is a transmission matrix `C3`:

| Network | `C3` | Meaning |
|---|---|---|
| `example == 0` (two edges) | `ones(2) - eye(2)` | full transmission: what leaves one edge enters the other |
| otherwise (three edges) | `(ones(3) - eye(3)) / 2` | equal split: each edge receives half of what leaves each of the other two |

Each column of `C3` sums to 1, so everything that arrives at a node is passed on to the other edges.

The step works as follows for each node:

1. **Collect incoming data.** For each attached edge, the solver takes the distribution moving towards the node:
    - Edge starts at the node (`sign = +1`): the first inner cell at `v < 0`.
    - Edge ends at the node (`sign = -1`): the last inner cell at `v > 0`, mirrored with `fliplr` so that `v` maps to `-v`.
2. **Mix.** The outgoing data is `fout = C3 * fin`.
3. **Write outgoing data.** `fout` is written into the ghost cell at the node end of each edge, for the velocities that point into the edge. Mirrored data is used for edges that start at the node. For the opposite velocities, the ghost cell copies the neighbouring inner cell.

!!! note
    The mirroring with `fliplr` relies on the velocity grid being symmetric around 0. The grid on `[-8, 8]` with cell midpoints has this property.
