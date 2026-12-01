# Macroscopic limit and Schwarz iteration

The macroscopic solvers `global_netnondc_hf` and `global_netnondc_m` solve the diffusion limit of the kinetic model as a convection-diffusion equation on each edge. At the nodes, the edges are coupled through optimized Robin transmission conditions, and the coupled problem is solved with a Schwarz domain-decomposition iteration.

The two solvers share the same numerical scheme. They differ only in how the node data is obtained ([coupling conditions](coupling-conditions.md)), in the constant `delta_2`, and in the output file name. Both support only network examples with `example > 0`, where nodes are junctions of three edges. Example 0 is handled by its own solver. See [Networks, edges and nodes](network-topology.md) for the examples.

## What is solved

On every edge the solvers evolve the quantity

```text
z = p - a^2 * rho,      a = sqrt(3)
```

The pressure `p` and the velocity `u` are constant on each edge. They come from the coupling step before the time loop starts and do not change in time. Only `z` evolves. The density follows from it after every time step:

```text
rho = (p - z) / a^2
```

The discrete system (see [Discretization on an edge](#discretization-on-an-edge)) is an implicit Euler step for

```text
dz/dt + u * dz/dx = tau * d^2z/dx^2
```

on each edge `[0, 1]`. Here `u` is the constant edge velocity and `tau` is the diffusion coefficient passed to the solver.

## Initial state and edge data

Before the time loop, the solvers prepare the edge data as follows:

1. `setup_network_topology(example)` returns the network and the boundary values `pB`, `uB`, `rhoB`. Every edge starts from `rho = 1`, `u = 0`, `p = 1`.
2. The macroscopic boundary values are turned into linearized kinetic distributions on a velocity grid on `[-8, 8]` with `nv` cells:

    ```text
    (rho + v*u + 0.5*(v^2 - 1)*(p - rho)) * M(v)
    ```

    `M` is the standard Maxwellian.
3. The solvers compute half-range velocity moments of the distribution that enters each node. They use `v > 0` at an edge end with `sign = -1` and `v < 0` at an edge end with `sign = +1`.
4. A coupling function turns these moments into one pressure, velocity and density per edge:
    - `global_netnondc_hf` calls `couplinghf` with the 0th, 1st and 2nd moments.
    - `global_netnondc_m` calls `couplingm` with the 1st and 2nd moments.
5. The initial density `rhoI` is 1 in the inner cells. The ghost cells take the densities of the left and right boundary distributions. The initial value is `z = pI - a^2 * rhoI`.

## Discretization on an edge

Each edge `[0, 1]` has `nx_inner` inner cells and one ghost cell at each end, so `nx = nx_inner + 2` and `dx = 1 / nx_inner`. The time step is fixed to `dt = dx`. The number of time steps is `round(t_end / dx)`.

For the inner cells, the tridiagonal system uses implicit Euler in time and central differences in space, with `zeta = tau / dx^2`:

| Entry | Value |
|---|---|
| main diagonal | `1/dt + 2*zeta` |
| sub-diagonal | `-zeta - u/(2*dx)` |
| super-diagonal | `-zeta + u/(2*dx)` |

The right-hand side of the inner rows is `z_old / dt`, where `z_old` is the solution at the start of the time step.

The ghost rows hold the conditions at the two edge ends. Each edge matrix is assembled once and factorized with `decomposition`. Every solve in the time loop reuses that factorization.

## Conditions at the edge ends

An edge end gets one of two kinds of condition. The field `ad` of the node determines which (see [Networks, edges and nodes](network-topology.md)).

Exterior ends (`ad == 0`)
:   The ghost row is an identity row, which gives a Dirichlet condition. The Dirichlet value is set once before the time loop to `p - a^2 * rho_coup` of that edge, where `rho_coup` is the density returned by the coupling function. During the Schwarz iteration the value is kept fixed.

Node-attached ends
:   The ghost row is replaced by a discrete Robin condition. It uses the edge velocity `u`, the sign `s` of the edge at the node and the Robin parameter `alpha(edge, node)`. In the code the row reads:

    | End | Ghost-cell coefficient | Adjacent inner-cell coefficient |
    |---|---|---|
    | `x = 1` (`s = -1`) | `alpha*delta_2/2 + u/2 - tau/dx` | `tau/dx + alpha*delta_2/2 + u/2` |
    | `x = 0` (`s = +1`) | `alpha*delta_2/2 - u/2 - tau/dx` | `tau/dx + alpha*delta_2/2 - u/2` |

    The right-hand side of this row uses the other edges at the same node. For each neighbouring edge `j`, it combines the values of `z` in that edge's ghost cell and adjacent inner cell with the weights

    ```text
    s0 =  tau/dx + alpha*delta_2/4 + s_j*u_j/2     (ghost cell)
    s1 = -tau/dx + alpha*delta_2/4 + s_j*u_j/2     (adjacent inner cell)
    ```

    Two constant terms are added. Both are computed once per node from the edge pressures and velocities:

    ```text
    C(node)      = 2 * sum_j p_j * s_j * u_j
    Cij(i, j)    = 3 * (s_i*u_i - s_j*u_j) + delta_2 * (p_i - p_j)
    term         = alpha * sum_j Cij(i, j) / 2 + C(node)
    ```

    The parameter `alpha` in a Robin row belongs to the edge end that receives the data. There is one parameter per pair (edge, node).

## Schwarz iteration

Within each time step, the edges are solved independently and exchange data at the nodes until the solution stops changing.

```mermaid
flowchart TD
    A[Start of time step: z_old = z] --> B[Build right-hand sides<br/>inner cells: z_old / dt<br/>exterior ends: Dirichlet value<br/>node ends: Robin data from neighbours, previous iterate]
    B --> C[Solve every edge independently<br/>with its factorized matrix]
    C --> D{"change dz <= 1e-12 * max(1, max|z|)<br/>or 100 iterations reached?"}
    D -- no --> B
    D -- yes --> E["Warning if dz > 1e-8"]
    E --> F["rho = (p - z) / a^2"]
    F --> G[Next time step]
```

- Each iteration builds all right-hand sides from the previous iterate. All edges are then solved with that same data.
- The change `dz` is the largest absolute difference between two successive iterates.
- The iteration stops when `dz <= 1e-12 * max(1, max(abs(z)))` or after 100 iterations.
- If `dz > 1e-8` at the end of a time step, the solver issues the warning `Schwarz iteration did not converge after <i> iterations (change <dz>).` See [Troubleshooting](../troubleshooting.md).

## Optimizing the Robin parameters

The speed of the Schwarz iteration depends on the Robin parameters `alpha`. The solvers choose them once, before the time loop, by minimizing a convergence factor at each node.

### Transmission factors

The solvers first compute, for each edge, the two roots of the characteristic equation of the discrete scheme:

```text
r1,2 = ((dx^2/dt + 2*tau) -/+ (dx/dt) * sqrt(dx^2 + 4*tau*dt + dt^2*u^2)) / (2*tau - u*dx)
```

From these roots they compute transmission factors `kappa`. The array `kappa` has one row per edge. Column 1 refers to the end `x = 0` and column 2 to the end `x = 1`. The factor at one end depends on the condition at the opposite end of the same edge:

- For an exterior edge, the factor at its node end follows from the Dirichlet condition at the far end. It is computed once.
- For an inner edge, the factor at one end follows from the Robin condition, and therefore from `alpha`, at the node at its other end. The helper `update_kappa` recomputes these factors after the parameters of a node change.

### Nodal spectral radius

For a node with `n` attached edges, the helper `node_spectral_radius` builds an `n x n` iteration matrix from the factors `kappa` at the node ends, the edge velocities and signs, `tau`, `dx`, `delta_2` and the candidate parameters. The off-diagonal entry `(i, j)` is

```text
[ tau*(1 - k_j)/dx + (al_i*delta_2/4 + s_j*u_j/2) * (1 + k_j) ]
-------------------------------------------------------------
[ tau*(k_i - 1)/dx + (al_i*delta_2/2 - s_i*u_i/2) * (1 + k_i) ]
```

The diagonal entries are zero. The objective is the spectral radius of this matrix, the largest absolute eigenvalue.

### Gauss-Seidel sweeps

The solvers optimize the parameters node by node:

1. All parameters start at 1. A start value of 0 would give a very small `fminsearch` simplex. `kappa` is then updated for every node.
2. One sweep visits the nodes in order. At each node, `fminsearch` minimizes the nodal spectral radius over the parameters of the edges at that node. It starts from their current values. `kappa` is updated right after each node, so the next node already sees the new values.
3. After each sweep, the solver prints one line:

    ```text
    alpha sweep <k>: max. nodal spectral radius <value>, max. change in alpha <value>
    ```

4. The sweeps stop when the largest change in `alpha` falls below `1e-6`, or after 20 sweeps.

The `fminsearch` options are `TolX = 1e-10`, `TolFun = 1e-8`, `MaxFunEvals = 5000` and `MaxIter = 5000`.

## Differences between the two solvers

| | `global_netnondc_hf` | `global_netnondc_m` |
|---|---|---|
| Coupling function | `couplinghf` | `couplingm` |
| Moments passed as `g` | `[rho1; u1; p1]` (0th, 1st, 2nd) | `[u1; p1]` (1st, 2nd) |
| `delta_2` | `2.9155` | `3*sqrt(2*pi)/(2*(pi-2))` (about 3.29) |
| Output file | `Data/min_non_hfex<...>testB.mat` | `Data/min_non_mex<...>.mat` |

Everything else on this page applies to both solvers. See [Junction coupling conditions](coupling-conditions.md) for the two coupling approaches and [Output files](../reference/output-files.md) for the saved variables.

## Fixed numerical parameters

None of these values can be set through arguments. They are constants in the code.

| Parameter | Value |
|---|---|
| `a` | `sqrt(3)` |
| Edge interval | `[0, 1]`, one ghost cell per end |
| Time step | `dt = dx = 1 / nx_inner` |
| Velocity grid (for the moments) | `nv` cells on `[-8, 8]` |
| Schwarz iterations per time step | at most 100 |
| Schwarz stopping tolerance | `1e-12 * max(1, max(abs(z)))` |
| Non-convergence warning threshold | `1e-8` |
| Robin parameter start value | 1 |
| Optimization sweeps | at most 20, stop when change in `alpha` < `1e-6` |

For the argument lists, see [global_netnondc_hf](../reference/global-netnondc-hf.md) and [global_netnondc_m](../reference/global-netnondc-m.md). For the kinetic reference these solvers approximate, see [Kinetic BGK model and reference solver](kinetic-model.md).
