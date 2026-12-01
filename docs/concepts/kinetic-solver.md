# Kinetic reference solver

`kinetic_net_non` solves the scaled kinetic BGK equation directly on every edge of a network, with kinetic coupling conditions at the nodes. Its results are the reference against which the diffusion-limit solvers [`global_netnondc_hf`](../usage/global-netnondc-hf.md) and [`global_netnondc_m`](../usage/global-netnondc-m.md) are compared.

This page explains what the solver computes in each step. For the argument list and the output file, see [kinetic_net_non](../usage/kinetic-net-non.md).

## The equation

The solver works with the perturbation `f` of the distribution `F = M + epsilon*f`, where `M` is the standard Maxwellian. On each edge it solves

```text
df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
```

Here `M[F]` is the local Maxwellian of `F`, `epsilon` is the scaling parameter (Knudsen number) and `tau` is the relaxation parameter. See the [model overview](index.md) for how this equation relates to the macroscopic limit.

!!! note "Deliberately naive"
    The solver uses explicit upwind transport with a time step proportional to `epsilon*dx` on the full velocity grid. This is intentional, so that it gives accurate reference values. As a consequence it is slow for small `epsilon`. The source states that a considerably faster approximation will be added to the repository; this is work in progress.

## Discretisation

Space
:   Every edge is parametrised on `[0, 1]` and divided into `nx_inner` cells of width `dx = 1/nx_inner`. One ghost cell is added at each end, so each edge has `nx = nx_inner + 2` cells.

Velocity
:   The velocity range `[-8, 8]` is divided into `nv` cells of width `dv = 16/nv` (default `nv = 500`). The grid points are the cell centres, so the grid is symmetric around 0. Moments are computed as sums over this grid times `dv`.

Distribution
:   `f` is stored as an array of size `nx` × `nv` × `nE`: position, velocity, edge.

The network itself (`nE`, `nN`, the cell array `N` and the boundary states `pB`, `uB`, `rhoB`) comes from `setup_network_topology(example)`. See [Network topology](network-topology.md).

## Boundary and initial states

All edges start from the macroscopic state `rho = 1`, `u = 0`, `p = 1`. From a macroscopic state `(rho, u, p)` the solver builds the linearised kinetic distribution

```text
(rho + v*u + 0.5*(v^2 - 1)*(p - rho)) * M
```

This gives two boundary distributions per edge, `BC_L` (at `x = 0`) and `BC_R` (at `x = 1`):

- At the free end of an exterior edge (the end not attached to a node), the state is taken from `pB`, `uB`, `rhoB`.
- At ends attached to a node, and at both ends of inner edges, the initial state `rho = p = 1`, `u = 0` is used.

### Well-prepared initial distribution

The initial distribution is chosen to be close to the macroscopic limit, so that no initial layer has to be resolved:

1. For each edge, the half-range moments (0th, 1st and 2nd) of the boundary distribution entering the network at the free end are computed: the positive velocities of `BC_L` for edges that end at their node, the negative velocities of `BC_R` for edges that start at their node.
2. These moments are passed to `couplinghf`, which returns a constant pressure `p_coup` and velocity `u_coup` per edge. See [Coupling conditions](coupling-conditions.md).
3. The density per edge is the mean of the densities of `BC_L` and `BC_R`.
4. Every cell of the edge is set to the linearised distribution of this density, `u_coup` and `p_coup`. The two ghost cells are set to `BC_L` and `BC_R`.

## Time step

The transport step is explicit, so the time step follows the CFL condition for the largest speed on the grid, `|v| = 8`:

```text
dt = epsilon * dx / 8
```

The last step is shortened so that the run ends exactly at `t_end`. Each time step consists of three parts.

```mermaid
flowchart TD
    A[Boundary conditions at the edge ends] --> B[Kinetic node coupling]
    B --> C[Upwind transport on inner cells]
    C --> D[Implicit BGK relaxation]
    D --> E{time < t_end?}
    E -- yes --> A
    E -- no --> F[Compute moments and save]
```

### 1. Boundary conditions

At both ends of every edge, the ghost cell is first filled by copying the adjacent inner cell (extrapolation of outgoing velocities). The incoming velocities are then overwritten: positive velocities at `x = 0` from `BC_L`, negative velocities at `x = 1` from `BC_R`. At free ends of exterior edges this is the final boundary condition; at node-attached ends it is replaced in the next step.

### 2. Kinetic node coupling

At each node, the solver collects the distribution leaving each attached edge into the node:

- for an edge that starts at the node (`sign = +1`), the negative velocities of the first inner cell;
- for an edge that ends at the node (`sign = -1`), the positive velocities of the last inner cell, mirrored with `fliplr` so that the entries line up with the negative velocities. On the symmetric grid, `fliplr` maps `v` to `-v`.

The outgoing distributions are obtained with the transmission matrix `C3`:

```text
fout = C3 * fin
```

| Example | Edges per node | `C3` | Meaning |
| --- | --- | --- | --- |
| 0 | 2 | `ones(2) - eye(2)` | Full transmission: what leaves one edge enters the other. |
| 1–5 | 3 | `(ones(3) - eye(3)) / 2` | Equal split: each edge receives half of what leaves each of the other two. |

The results are written into the ghost cells at the node as incoming velocities (mirrored back for edges starting at the node). The outgoing velocities in these ghost cells are copied from the adjacent inner cell.

### 3. Transport and relaxation

Transport
:   First-order upwind on the inner cells: backward differences for `v > 0`, forward differences for `v < 0`, with factor `dt/(epsilon*dx)`.

Moments
:   After transport, the solver computes the moments of `f` on the inner cells: `rhoK` (sum of `f`), `uK` (sum of `v*f`) and `TK` (sum of `(v^2 - 1)*f`).

Local Maxwellian
:   From these it forms density, velocity and temperature of the full distribution `F = M + epsilon*f`:

    ```text
    rhoF = 1 + epsilon*rhoK
    uF   = epsilon*uK / rhoF
    TF   = 1 + epsilon*TK / rhoF - epsilon^2 * uK^2 / rhoF^2
    M_F  = rhoF / sqrt(2*pi*TF) * exp(-(v - uF)^2 / (2*TF))
    ```

Relaxation
:   The relaxation step is implicit in `f` and uses `M_F` from the transported state:

    ```text
    f_new = ( f + dt/(epsilon^3*tau) * (M_F - M) ) / ( 1 + dt/(epsilon^2*tau) )
    ```

    Because `f` is treated implicitly, the stiff relaxation term with `1/(epsilon^2*tau)` does not restrict the time step. The restriction `dt = epsilon*dx/8` comes from the transport step alone.

## Cost

With `dt = epsilon*dx/8`, a run needs about `8 * t_end * nx_inner / epsilon` time steps, and each step works on all `nx * nv * nE` entries of `f`. Halving `epsilon` therefore doubles the run time. For long runs the solver writes a checkpoint every 600 seconds of wall-clock time; see [kinetic_net_non](../usage/kinetic-net-non.md) and [Troubleshooting](../troubleshooting.md).

## Output quantities

At the end of the run (and at each checkpoint) the solver computes the moments of the perturbation `f` on all `nx` cells of every edge, including the ghost cells:

| Variable | Definition |
| --- | --- |
| `rhoK` | sum of `f` over `v`, times `dv` |
| `uK` | sum of `v*f`, times `dv` |
| `pK` | sum of `v^2*f`, times `dv` |
| `TK` | sum of `(v^2 - 1)*f`, times `dv` |

Each is an `nx` × `nE` array. These are moments of `f`, not of `F`. The file names and stored variables are listed in [Output files](../reference/output-files.md).
