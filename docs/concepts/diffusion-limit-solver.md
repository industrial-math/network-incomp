# Diffusion-limit solver and Schwarz iteration

`global_netnondc_hf` and `global_netnondc_m` solve the diffusion limit of the kinetic model as a convection-diffusion problem for `z = p - a^2*rho` on every edge. The edges are coupled at the nodes by optimized Robin transmission conditions and solved with a Schwarz domain-decomposition iteration. This page describes the numerical method in both solvers. Apart from the coupling routine and one constant, the two solvers are the same.

!!! note "Supported networks"
    Both solvers support only `example > 0`, where nodes are junctions of three edges. Example 0 has its own solver. See [Network representation](network-topology.md) and [Network examples](../reference/network-examples.md).

## What is solved

The solver works with the variable

```text
z = p - a^2 * rho        with a = sqrt(3) (sound speed)
```

on each edge. Pressure `pI` and velocity `uI` come from the macroscopic coupling conditions, which `couplinghf` or `couplingm` compute once before the time loop (see [Macroscopic coupling conditions](coupling-conditions.md)). They are constant per edge, in space and in time. Only `z` evolves. After each time step the solver recovers the density from it:

```text
rhoI = (pI - z) / a^2
```

The inner rows of the edge systems discretize a convection-diffusion equation with diffusion coefficient `tau` and the coupled velocity `u` of the edge.

## Grid and time stepping

Every edge is the interval `[0, 1]`.

| Quantity | Value in the code |
|---|---|
| Inner cells per edge | `nx_inner` (argument) |
| Ghost cells | one at each edge end (`nbc = 1`) |
| Cells per edge in total | `nx = nx_inner + 2` |
| Cell width | `dx = 1 / nx_inner` |
| Time step | `dt_incomp = dx` |
| Number of time steps | `round(t_end / dx)` |

The time discretization is implicit Euler and the space discretization uses central differences. With `zeta = tau/dx^2`, the row of inner cell `i` of an edge with velocity `u` is:

```text
(-zeta - u/(2*dx)) * z(i-1) + (1/dt + 2*zeta) * z(i) + (-zeta + u/(2*dx)) * z(i+1) = z_old(i) / dt
```

The matrix of each edge is sparse and tridiagonal. It is built once and factorized once with `decomposition`. Every later solve on that edge reuses the factorization.

The ghost rows hold the boundary conditions. By default a ghost row is an identity row, which is a Dirichlet condition. At edge ends that are attached to a node, the solver replaces the ghost row with a Robin condition, described below.

## Initial state and exterior boundaries

The initial density on the inner cells is the density moment of the linearized initial distribution, with `rho0 = 1`, `u0 = 0` and `p0 = 1` on every edge. The ghost cells take the density moments of the boundary distributions. The solver then sets `z = pI - a^2*rhoI`.

An edge with `ad == 0` at a node has an exterior end, which is the end not attached to that node. At the exterior end `z` is fixed to a Dirichlet value that uses the coupled density `rho_coup`:

| Edge orientation at the node | Exterior end | Dirichlet value |
|---|---|---|
| `sign = -1` (edge ends at the node, `x = 1`) | `x = 0`, first row | `z(1) = pI - a^2*rho_coup` |
| `sign = +1` (edge starts at the node, `x = 0`) | `x = 1`, last row | `z(end) = pI - a^2*rho_coup` |

The Schwarz iteration copies this value into the right-hand side at every iteration, so it stays fixed during the run.

## Robin transmission conditions at nodes

Each edge end attached to node `iN` gets a Robin condition with its own parameter `alpha_opt(IE, iN)`. The condition combines the ghost cell `z_g` and the adjacent inner cell `z_a` of the edge. With `s` the edge's `sign` at the node and `u` its velocity, the matrix row is:

```text
(alpha*delta_2/2 - s*u/2) * (z_g + z_a) + (tau/dx) * (z_a - z_g)
```

The right-hand side of this row comes from the other edges `j` at the same node. Their values are taken from the previous Schwarz iterate:

```text
sum over j of [ (alpha*delta_2/4 + s_j*u_j/2) * (z_g,j + z_a,j) + (tau/dx) * (z_g,j - z_a,j) ]
  + alpha * sum(Cij(i,:)) / 2 + C
```

The constant terms depend only on the coupled pressure and velocity at the node:

```text
C        = 2 * sum_k p_k * s_k * u_k
Cij(i,j) = 3 * (s_i*u_i - s_j*u_j) + delta_2 * (p_i - p_j)
```

`Cij` is stored as a 3×3 array per node, which matches the three-edge junctions of `example > 0`.

## Optimizing the Robin parameters

The parameters `alpha` control how fast the Schwarz iteration converges. Before the time loop the solver picks them by minimizing, node by node, the spectral radius of the Robin iteration at that node.

### Transmission factors

For every edge the solver computes the two roots of the characteristic equation of the discrete scheme:

```text
r1,2 = ( (dx^2/dt + 2*tau) -/+ (dx/dt) * sqrt(dx^2 + 4*tau*dt + dt^2*u^2) ) / (2*tau - u*dx)
```

From these roots it builds transmission factors `kappa(IE, 1)` for the end `x = 0` and `kappa(IE, 2)` for the end `x = 1`. The factor at one end depends on the condition at the opposite end:

- For exterior edges it follows from the Dirichlet condition and is computed once.
- For inner edges it follows from the Robin condition at the other node. The local helper `update_kappa` recomputes it whenever the `alpha` values of that node change.

### Nodal spectral radius

The local helper `node_spectral_radius` builds an `n × n` matrix `Mi` for node `iN`, where `n` is the number of edges at the node. For `j ≠ i` its entries are:

```text
Mi(i,j) = [ tau*(1 - k_j)/dx + (alpha_i*delta_2/4 + s_j*u_j/2) * (1 + k_j) ]
        / [ tau*(k_i - 1)/dx + (alpha_i*delta_2/2 - s_i*u_i/2) * (1 + k_i) ]
```

Here `k_i` and `k_j` are the transmission factors at the node-attached ends. The function returns `max(abs(eig(Mi)))`.

### Sweeps over the nodes

The transmission factor of an inner edge depends on the parameters at its other node, so the parameters of neighbouring nodes affect each other. The solver therefore optimizes them in Gauss-Seidel sweeps:

1. Start with `alpha_opt = ones(nE, nN)`. The code comments note that a start value of 0 gives a tiny `fminsearch` simplex. Initialize `kappa` with `update_kappa` for every node.
2. For each node in turn, minimize `node_spectral_radius` over the `alpha` values of the attached edge ends with `fminsearch`. The options are `TolX = 1e-10`, `TolFun = 1e-8`, `MaxFunEvals = 5000` and `MaxIter = 5000`. Then update `kappa` with the new values.
3. Repeat for at most 20 sweeps. Stop early when the largest change in `alpha` during a sweep is below `1e-6`.

After each sweep the solver prints one line:

```text
alpha sweep 1: max. nodal spectral radius 1.23e-01, max. change in alpha 4.56e-01
```

The numbers above are placeholders. The first value is the largest spectral radius over all nodes after the sweep. Values well below 1 mean fast convergence of the Schwarz iteration. The second value is the convergence measure of the sweeps.

## Schwarz iteration

Each time step runs a Schwarz domain-decomposition iteration over all edges:

```mermaid
flowchart TD
    A[Start of time step: z_old = z] --> B[Build right-hand sides from z_old and the previous iterate]
    B --> C[Solve every edge independently with its factorized matrix]
    C --> D{"dz <= 1e-12 * max(1, max|z|) or 100 iterations?"}
    D -- no --> B
    D -- yes --> E["Warn if dz > 1e-8"]
    E --> F["rhoI = (pI - z) / a^2"]
```

- **Right-hand sides.** The inner rows use `z_old / dt`. The exterior ends keep their Dirichlet value. The node-attached ends get the Robin data computed from the neighbouring edges' previous iterate.
- **Edge solves.** The solver first assembles all right-hand sides from the same previous iterate, then solves every edge independently.
- **Stopping criterion.** The iteration stops when the largest change `dz = max(abs(z - z_prev))` is at most `1e-12 * max(1, max(abs(z)))`, or after 100 iterations.
- **Warning.** If `dz` is still above `1e-8` at the end, MATLAB prints:

  ```text
  Schwarz iteration did not converge after <i> iterations (change <dz>).
  ```

  The run continues with the current iterate. See [Troubleshooting](../troubleshooting.md).

## Differences between the two solvers

| | `global_netnondc_hf` | `global_netnondc_m` |
|---|---|---|
| Coupling routine | `couplinghf` (half-moment approximation) | `couplingm` (Maxwellian node conditions) |
| Moments passed to coupling | 0th, 1st and 2nd half-range moments: `g = [rho1; u1; p1]` | 1st and 2nd half-range moments: `g = [u1; p1]` |
| `delta_2` | `2.9155` | `(3*sqrt(2*pi)) / (2*(pi-2))`, about 3.29 |
| Output file | `Data/min_non_hfex<...>testB.mat` | `Data/min_non_mex<...>.mat` |

`delta_2` appears in the Robin conditions, in the constants `Cij` and in the `alpha` optimization. The two solvers therefore use different Robin parameters even on the same network. The grid, time stepping, optimization and Schwarz iteration are identical. Both solvers save `rhoI`, `uI`, `pI` and `z` with one row per cell (ghost cells included) and one column per edge. See [Output files](../reference/output-files.md).

## Related pages

- [Macroscopic coupling conditions](coupling-conditions.md): where `pI`, `uI` and `rho_coup` come from.
- [Kinetic BGK model and node coupling](kinetic-model.md): the kinetic reference solver.
- [Function reference](../reference/functions.md): signatures of the solvers and the helpers `node_spectral_radius` and `update_kappa`.
- [First run](../getting-started/first-run.md): calling a solver on example 1.
