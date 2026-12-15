# Schwarz iteration and Robin parameters

The macroscopic solvers `global_netnondc_hf` and `global_netnondc_m` advance the limit equation in time edge by edge. At the nodes, the edges exchange data through optimized Robin transmission conditions, and a Schwarz domain-decomposition iteration makes the edge solutions consistent at each time step. This page describes that scheme as it is implemented in `src/global_netnondc_hf.m` and `src/global_netnondc_m.m`.

Both solvers use the same scheme. They differ only in the coupling function that provides the constant pressure and velocity per edge (`couplinghf` or `couplingm`, see [Coupling conditions](coupling-conditions.md)) and in the constant `delta_2`.

`ex0_netnondc_hf` (`src/ex0_netnondc_hf.m`) uses this scheme for example 0, the two-edge network. Its differences are listed in [Example 0 (`ex0_netnondc_hf`)](#example-0-ex0_netnondc_hf).

## What is solved on each edge

The unknown on every edge is `z = p - a^2*rho` with `a = sqrt(3)`. Before the time loop, the coupling function returns one pressure value `pI` and one velocity value `uI` per edge. These values stay constant in space and time. Only `z` evolves, and after every time step the density is recovered as

```matlab
rhoI = (pI - z) / a^2;
```

The interior rows of the system matrix are built from these quantities:

| Quantity | Value in the code |
|---|---|
| `zeta` | `tau / dx^2` |
| main diagonal | `1/dt + 2*zeta` |
| sub-diagonal | `-zeta - u/(2*dx)` |
| super-diagonal | `-zeta + u/(2*dx)` |

This is an implicit Euler step with central differences for a convection-diffusion equation with constant velocity `u = uI` and diffusion coefficient `tau`. The right-hand side in the inner cells is `z_old / dt`, where `z_old` is the solution at the previous time step.

## Discretization

Every edge is the interval [0, 1]. For the conventions on edge orientation, see [Network topology](network-topology.md).

| Setting | Value |
|---|---|
| Inner cells per edge | `nx_inner` (input argument) |
| Ghost cells | one at each end (`nbc = 1`) |
| Rows per edge | `nx = nx_inner + 2` |
| Cell width | `dx = 1 / nx_inner` |
| Time step | `dt = dx` |
| Number of time steps | `round(t_end / dx)` |

Row 1 of an edge is the ghost cell at x = 0, and row `nx` is the ghost cell at x = 1. The ghost rows carry the boundary conditions. Every ghost row starts as an identity row, which is a Dirichlet condition. The ghost rows at ends attached to a node are then replaced by Robin rows.

The matrix of each edge is assembled once and factorized once with `decomposition`. Each Schwarz iteration only solves with the stored factorization.

## Exterior ends: Dirichlet values

An edge end with `ad == 0` lies on the boundary of the network. At such an end, the solver sets `z` once from the coupled state:

```matlab
z(.., IE) = pI(.., IE) - a^2 * rho_coup(IE);
```

The ghost row is left as an identity row. In every Schwarz iteration, the right-hand side at that row is the current ghost value, so the value is kept fixed.

## Node ends: Robin transmission conditions

At an end attached to node `iN`, the ghost row of edge `IE` becomes a Robin condition. The condition uses the parameter `alpha_opt(IE, iN)` and the constant `delta_2`:

| Solver | `delta_2` |
|---|---|
| `global_netnondc_hf` | `2.9155` |
| `global_netnondc_m` | `3*sqrt(2*pi) / (2*(pi-2))` (about 3.2936) |

With `c = alpha_opt(IE, iN) * delta_2 / 2` and `u = uI(IE)`, the Robin rows are:

=== "Edge ends at the node (sign = -1, x = 1)"

    ```text
    row nx:  (c + u/2 - tau/dx) * z(nx) + (tau/dx + c + u/2) * z(nx-1)
    ```

=== "Edge starts at the node (sign = +1, x = 0)"

    ```text
    row 1:   (c - u/2 - tau/dx) * z(1) + (tau/dx + c - u/2) * z(2)
    ```

The right-hand side of a Robin row is built from the other edges `j` at the same node. Each neighbouring edge contributes its node-side ghost value `z_j(ghost)` and the value in the adjacent inner cell `z_j(inner)`. These values come from the previous Schwarz iterate:

```text
rhs = sum over j of [ s0_j * z_j(ghost) + s1_j * z_j(inner) ]
      + alpha * sum(Cij(ie, :, iN)) / 2 + C(iN)

s0_j =  tau/dx + alpha*delta_2/4 + sign_j * u_j / 2
s1_j = -tau/dx + alpha*delta_2/4 + sign_j * u_j / 2
```

The constant terms are computed once per node from the coupled pressures and velocities of the attached edges:

```matlab
sign_uI = N{iN}.sign .* uI(1, N{iN}.iE);
pI_val  = pI(1, N{iN}.iE);
C(iN, 1)    = 2 * pI_val * sign_uI';
Cij(:,:,iN) = 3 * (sign_uI' - sign_uI) + delta_2 * (pI_val' - pI_val);
```

!!! note
    `Cij` is allocated as a 3 × 3 array per node, and the Robin data of an edge is built from its two neighbouring edges. The scheme therefore requires exactly three edges per node, which matches the built-in examples with `example > 0`. The solvers check this at the start and stop with an error for any other node.

## Choosing the Robin parameters

The Robin parameters determine how fast the Schwarz iteration converges. The solvers choose them by minimizing a convergence factor of the discrete iteration at each node. They do this once, before the time loop.

### Roots and transmission factors

For every edge, the solvers compute the two roots of the characteristic equation of the discrete scheme:

```text
root(1,2) = ( (dx^2/dt + 2*tau) -/+ (dx/dt) * sqrt(dx^2 + 4*tau*dt + dt^2*u^2) ) / (2*tau - u*dx)
```

From these roots they compute transmission factors `kappa`, stored as an `nE × 2` array. Column 1 belongs to the end x = 0 and column 2 to the end x = 1. The factor at a node end depends on the condition at the opposite end of the edge:

- Exterior edges: the factor is fixed by the Dirichlet condition at the exterior end. It is computed once.
- Inner edges: the factor depends on the Robin condition, and therefore on `alpha`, at the neighbouring node. The local function `update_kappa(kappa, alpha_opt, iN, ...)` recomputes these factors for the inner edges of node `iN` at their other end, using `c = (-s*u + alpha*delta_2)/2`.

### Nodal spectral radius

The local function `node_spectral_radius(al, tau, dx, kappa, uI, iN, N, delta_2)` builds an `n × n` iteration matrix `Mi` for node `iN`, where `n` is the number of attached edges. It returns the largest absolute eigenvalue of `Mi`.

The diagonal of `Mi` is zero. For `i ≠ j`, the entries are:

```text
Mi(i,j) = [ tau*(1 - k_j)/dx + (al_i*delta_2/4 + s_j*u_j/2) * (1 + k_j) ]
        / [ tau*(k_i - 1)/dx + (al_i*delta_2/2 - s_i*u_i/2) * (1 + k_i) ]
```

`k_i` and `k_j` are the transmission factors of the edges at this node, and `s` is the edge sign.

### Node-by-node optimisation

The parameters are optimized one node at a time rather than all at once. This is a Gauss-Seidel sweep over the nodes:

1. All entries of `alpha_opt` (size `nE × nN`) start at 1. The code comment notes that a start value of 0 gives a tiny `fminsearch` simplex. `kappa` is then updated once for every node.
2. In each sweep, the following happens for every node in turn:
    - `fminsearch` minimizes `node_spectral_radius` over the parameters of the edges attached to that node, starting from their current values.
    - `kappa` is updated with `update_kappa` before the next node is processed.
3. After each sweep, the solver computes the largest change in `alpha_opt` and prints one line:

    ```text
    alpha sweep <k>: max. nodal spectral radius <value>, max. change in alpha <value>
    ```

4. The sweeps stop when the largest change is below `1e-6`, or after 20 sweeps.

The `fminsearch` options are:

| Option | Value |
|---|---|
| `TolX` | `1e-10` |
| `TolFun` | `1e-8` |
| `MaxFunEvals` | `5000` |
| `MaxIter` | `5000` |

The printed spectral radius is the largest of the nodal minima found in that sweep. A value well below 1 means fast convergence of the Schwarz iteration at every node.

## The Schwarz iteration in each time step

Every time step runs the following loop:

```mermaid
flowchart TD
    A[Start time step: z_old = z] --> B[Build right-hand side per edge]
    B --> B1[Inner cells: z_old / dt]
    B --> B2[Exterior ends: keep Dirichlet value]
    B --> B3[Node ends: Robin data from neighbouring edges, previous iterate]
    B1 --> C[Solve every edge independently with its factorized matrix]
    B2 --> C
    B3 --> C
    C --> D{"dz <= 1e-12 * max(1, max|z|) or 100 iterations?"}
    D -- no --> B
    D -- yes --> E["Warn if dz > 1e-8; rhoI = (pI - z) / a^2"]
```

- All edges use the values of the previous iterate, so the edge solves within one iteration are independent of each other.
- `dz` is the largest absolute change of `z` between two iterates.
- The iteration stops when `dz <= 1e-12 * max(1, max(abs(z(:))))`, or after at most 100 iterations.
- If `dz > 1e-8` after the loop, MATLAB prints the warning `Schwarz iteration did not converge after <i> iterations (change <dz>).` The time step is still completed. See [Troubleshooting](../troubleshooting.md).

## Example 0 (`ex0_netnondc_hf`)

`ex0_netnondc_hf(tau, t_end, nx_inner, nv)` applies the same discretization, Robin transmission conditions and Schwarz iteration to example 0: one node with two edges that both start there, with full transmission. It gets its coupling data from `couplinghf`. It differs from the scheme above in these points:

| | `ex0_netnondc_hf` | `global_netnondc_hf` |
|---|---|---|
| `delta_2` | `sqrt(2*pi)/(2*(pi-2))` | `2.9155` |
| Exterior `kappa` | written with `q`, a power of `r1/r2` with `\|q\| < 1`, to avoid overflow | written with powers of `root(1, IE)` and `root(2, IE)` |
| Robin parameters | closed form, no sweeps | node-by-node `fminsearch` sweeps |
| `s0`, `s1` | use `alpha*delta_2/2` | use `alpha*delta_2/4` |
| Constant term of the Robin data | `alpha*Cij(IE, jE) + C` | `alpha*sum(Cij(ie, :, iN))/2 + C` |
| `Cij` | `delta_2*(p_i - p_j)` | `3*(s_i*u_i - s_j*u_j) + delta_2*(p_i - p_j)` |

Exterior transmission factors
:   For an edge that starts at the node, `q = (r1/r2)^nx` and `kappa(IE, 1) = (r2*q - r1) / (q - 1)`. For an edge that ends at the node, `q = (r1/r2)^(nx-1) * (1+r2)/(1+r1)` and `kappa(IE, 2) = (1 - q) / (r2 - q*r1)`.

Robin parameters
:   With two edges, `alpha_opt` is chosen in closed form so that the Robin data of the neighbouring edge `j` carries no error. The Schwarz iteration then converges in two steps:

    ```text
    alpha_opt(IE) = (2*tau*(k_j - 1)/((k_j + 1)*dx) - s_j*u_j) / delta_2
    ```

    Here `k_j` is the transmission factor of edge `j` at the node, `s_j` its sign and `u_j` its velocity.

Constant terms
:   `Cij` has no velocity term. For example 0, `s_i*u_i = -s_j*u_j`, so the term `3*(s_i*u_i - s_j*u_j)` would put a jump into rho. Without it, rho is continuous at the node (`z_i - z_j = p_i - p_j`). `C = 2 * pI_val * sign_uI'` vanishes for example 0.

With full transmission the node is invisible: the two edges form one interval. The result therefore equals the solution of the same scheme on [-1, 1].

After the time loop, `ex0_netnondc_hf` prints the minimum and maximum number of Schwarz iterations per time step. It saves its results to `Data/non_hfex0<...>.mat`.

## Related pages

- [Coupling conditions](coupling-conditions.md): how `pI`, `uI` and `rho_coup` are obtained.
- [global_netnondc_hf](../usage/global-netnondc-hf.md) and [global_netnondc_m](../usage/global-netnondc-m.md): arguments and output files.
- [Function reference](../reference/functions.md): signatures of `node_spectral_radius` and `update_kappa`.
