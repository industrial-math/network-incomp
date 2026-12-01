# couplinghf and couplingm

`couplinghf` and `couplingm` compute the macroscopic state on each edge from kinetic boundary data. Each one sets up and solves a linear system that combines conditions at the network nodes with conditions at the exterior edge ends. They share the same signature and return a constant pressure, velocity and density per edge. They differ in the boundary conditions they use and in the size of the system. For the background, see [Junction coupling conditions](../concepts/coupling-conditions.md).

## Signatures

```matlab
[S, q, rho] = couplinghf(example, g, nE, nN, N)
[S, q, rho] = couplingm(example, g, nE, nN, N)
```

Both files are in `scr/`. They are not entry points. The solvers call them:

| Function | Called by | Call in the caller |
|---|---|---|
| `couplinghf` | [`global_netnondc_hf`](global-netnondc-hf.md) | `[p_coup, u_coup, rho_coup] = couplinghf(example, g, nE, nN, N)` with `g = [rho1; u1; p1]` |
| `couplinghf` | [`kinetic_net_non`](kinetic-net-non.md) | `[p_coup, u_coup] = couplinghf(example, g, nE, nN, N)` with `g = [rho1; u1; p1]`, used for the well-prepared initial condition |
| `couplingm` | [`global_netnondc_m`](global-netnondc-m.md) | `[p_coup, u_coup, rho_coup] = couplingm(example, g, nE, nN, N)` with `g = [u1; p1]` |

## Inputs

Both functions check their inputs with a MATLAB `arguments` block:

| Argument | Validation | Meaning |
|---|---|---|
| `example` | `(1,1) double` | ID of the network topology. `0` selects a hard-coded system. Any other value selects the general junction assembly. |
| `g` | `(:,:) double` | Half-range moments of the kinetic distribution that enters each node, one column per edge (see below). |
| `nE` | `(1,1) double` | Number of edges. |
| `nN` | `(1,1) double | Number of nodes. |
| `N` | `cell` | Node description from [`setup_network_topology`](setup-network-topology.md): `N{iN}.iE`, `N{iN}.sign`, `N{iN}.ad`. |

A non-scalar `example`, `nE` or `nN`, or an `N` that is not a cell array, makes MATLAB stop with a validation error. The block does not check the size of `g`.

### Shape of `g`

Column `IE` of `g` holds the half-range moments of the distribution on edge `IE` that enters the node. The solvers compute these from the linearized boundary distributions: over `v > 0` for edges with `sign = -1`, and over `v < 0` for edges with `sign = +1`.

| Function | Junction examples (`example ≠ 0`) | Rows |
|---|---|---|
| `couplinghf` | `3 x nE` | `rho1` (0th moment), `u1` (1st moment), `p1` (2nd moment) |
| `couplingm` | `2 x nE` | `u1` (1st moment), `p1` (2nd moment) |

In the junction branch, only the columns of edges with an exterior end (`N{iN}.ad(ie) == 0`) are read. In the `example == 0` branch, both functions read `g(:,1)` and `g(:,2)` into three entries each. That branch therefore needs `g` with three rows in both functions.

!!! note
    The `example == 0` branch of `couplingm` is identical to the one in `couplinghf`. It expects a three-row `g`. `global_netnondc_m` passes a two-row `g`, and its header states that only `example > 0` is supported.

## Outputs

The solution vector `m` is split into blocks of length `nE`. The first three blocks are returned as row vectors of size `1 x nE`, one value per edge:

| Output | Block of `m` | Used by the solvers as |
|---|---|---|
| `S` | `m(1:nE)` | pressure (`p_coup`) |
| `q` | `m(nE+1:2*nE)` | velocity (`u_coup`) |
| `rho` | `m(2*nE+1:3*nE)` | density (`rho_coup`) |

`couplinghf` has a fourth block, `m(3*nE+1:4*nE)`. It is part of the system but is not returned. The `example == 0` branch also has `4*nE` unknowns in both functions.

## Linear system and solver

| | `couplinghf` | `couplingm` |
|---|---|---|
| Unknowns (junction examples) | `4*nE` | `3*nE` |
| `del1` (junction examples) | `0.528767` | `4/(3*sqrt(2*pi))` |
| Equations per exterior edge end | 3 | 2 |
| Dummy equations per inner edge | 2 | 1 |
| Solver (junction examples) | backslash, `m = A \ b` | `linsolve(A, b)` |
| `example == 0` | hard-coded `8 x 8` system, `del1 = 4/sqrt(2*pi)`, solved with `linsolve(A, b)` | same as `couplinghf` |

`couplinghf`, and the `example == 0` branch of both functions, also use these constants:

| Constant | Value |
|---|---|
| `alpha` | `(5*pi - 16) / (sqrt(2*pi) * (pi - 3))` |
| `beta` | `(3*pi - 10) / (pi - 3)` |
| `gamma` | `(3*pi - 8) / (sqrt(2*pi) * (pi - 3))` |
| `lambda` | `sqrt(alpha + 2*gamma) / (nthroot(2*pi, 4) * alpha)` |

### Assembly for junction examples

For `example ≠ 0`, the matrix is assembled in a loop over the nodes `iN` and their attached edges.

Node equations
:   Rows `(iN-1)*3+1` to `iN*3` hold three equations per node, with right-hand side zero. Let `s_i` be `N{iN}.sign(ie)` for the edge at position `ie`. The three rows say:

    - `sum_i s_i q_i = 0`
    - `S_1 + del1 s_1 q_1 = S_2 + del1 s_2 q_2`
    - `S_2 + del1 s_2 q_2 = S_3 + del1 s_3 q_3`

    The `switch` over the position `ie` handles positions 1, 2 and 3 only, so these equations assume nodes with at most three edges. See [Adding a network example](../guides/add-network.md).

Boundary equations
:   Each exterior edge end (`ad == 0`) adds equations below the `3*nN` node rows. `couplinghf` adds three and `couplingm` adds two. The right-hand side is `g(:, IE)`. The coefficients depend on the edge orientation (see below).

Dummy equations
:   Each inner edge adds rows at the bottom of `A`, filled upwards. An inner edge is processed once, at the node where `ad > iN`. In `couplinghf` the two rows set the `rho` unknown and the fourth unknown of that edge to zero. In `couplingm` the single row sets the `rho` unknown to zero. The code comment describes these as dummy equations added for regularity.

??? note "Boundary equation coefficients"
    `w` denotes the fourth, unreturned unknown of `couplinghf`. Let `c = ((gamma*beta - alpha)/(alpha*gamma) - lambda)/2` and `d = -lambda*alpha/(2*gamma)`.

    === "couplinghf"

        | Row | RHS | `S` | `q` | `rho` | `w` |
        |---|---|---|---|---|---|
        | 1, `sign < 0` | `rho1` | 0 | `1/sqrt(2*pi)` | `1/2` | `c` |
        | 2, `sign < 0` | `u1` | `1/(2*sqrt(2*pi))` | `1/2` | `1/(2*sqrt(2*pi))` | `1/2` |
        | 3, `sign < 0` | `p1` | `1/2` | `2/sqrt(2*pi)` | 0 | `d` |
        | 1, `sign > 0` | `rho1` | 0 | `-1/sqrt(2*pi)` | `1/2` | `c` |
        | 2, `sign > 0` | `u1` | `-1/(2*sqrt(2*pi))` | `1/2` | `-1/(2*sqrt(2*pi))` | `-1/2` |
        | 3, `sign > 0` | `p1` | `1/2` | `-2/sqrt(2*pi)` | 0 | `d` |

    === "couplingm"

        | Row | RHS | `S` | `q` | `rho` |
        |---|---|---|---|---|
        | 1, `sign < 0` | `u1` | `1/(2*sqrt(2*pi))` | `1/2` | `1/(2*sqrt(2*pi))` |
        | 2, `sign < 0` | `p1` | `1/2` | `2/sqrt(2*pi)` | 0 |
        | 1, `sign > 0` | `u1` | `-1/(2*sqrt(2*pi))` | `1/2` | `-1/(2*sqrt(2*pi))` |
        | 2, `sign > 0` | `p1` | `1/2` | `-2/sqrt(2*pi)` | 0 |

### Example 0

For `example == 0` (two edges, one node), neither function loops over `N`. Both build the same fixed `8 x 8` matrix with `del1 = 4/sqrt(2*pi)`:

- Rows 1–6 are boundary equations for edges 1 and 2, with right-hand sides `g(:,1)` and `g(:,2)`.
- Row 7 is `q_1 + q_2 = 0`.
- Row 8 is `S_1 - S_2 + del1 (q_1 + q_2) = 0`.

The vector `b` is created with `nE*4` entries, so the branch assumes `nE = 2`.

## Example

The following reproduces the call made by `global_netnondc_hf` for network example 1, with a boundary state `rho = 1`, `u = 0`, `p` from `pB` on every edge. Run it from `scr/`:

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(1);

nv = 500; dv = 16/nv;
v  = -8 + dv/2 : dv : 8 - dv/2;
M  = exp(-v.^2/2) / sqrt(2*pi);
BC = (rhoB' + v.*uB' + 0.5*(v.^2 - 1).*(pB' - rhoB')) .* M;

vm = v < 0;   % all edges of example 1 start at the node (sign = +1)
g = [sum(BC(:, vm), 2)'          * dv;   % rho1
     sum(BC(:, vm) .* v(vm), 2)'  * dv;   % u1
     sum(BC(:, vm) .* v(vm).^2, 2)' * dv]; % p1

[S, q, rho] = couplinghf(1, g, nE, nN, N);      % g is 3 x nE
[S, q, rho] = couplingm(1, g(2:3, :), nE, nN, N); % g is 2 x nE
```

This simplified example sets the boundary state directly from `pB`, `uB` and `rhoB`. The solvers derive the state on each edge from the edge orientation; see [Networks, edges and nodes](../concepts/network-topology.md).
