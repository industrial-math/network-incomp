# Kinetic BGK model and reference solver

`kinetic_net_non` solves a scaled, linearized BGK equation on every edge of a network and couples the edges at the nodes through kinetic transmission conditions. Its results serve as the reference against which the diffusion-limit solvers `global_netnondc_hf` and `global_netnondc_m` are compared.

## The model

On each edge, the solver works with a perturbation `f(x, v, t)` of the global Maxwellian. The full distribution is

```text
F = M + epsilon * f,      M(v) = exp(-v^2 / 2) / sqrt(2*pi)
```

The perturbation satisfies the scaled BGK equation

```text
df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
```

where

`epsilon`
:   is the scaling parameter (Knudsen number). The diffusion limit is `epsilon -> 0`.

`tau`
:   is the relaxation parameter.

`M[F]`
:   is the local Maxwellian of the full distribution `F`. It is built from the density, velocity and temperature of `F`.

Each edge is the interval `[0, 1]`. The way edges and nodes are described is explained in [Networks, edges and nodes](network-topology.md).

## Boundary distributions

Boundary data at the free ends of exterior edges, and the initial state, are given as macroscopic triples `(rho, u, p)`. The solver turns each triple into a linearized kinetic distribution:

```text
f_B(v) = ( rho + v*u + 0.5*(v^2 - 1)*(p - rho) ) * M(v)
```

The solver builds two such distributions per edge: `BC_L` at `x = 0` and `BC_R` at `x = 1`. All edges start from the state `rho = 1`, `u = 0`, `p = 1`. The prescribed values `rhoB`, `uB`, `pB` from [`setup_network_topology`](../reference/setup-network-topology.md) are placed at the end of an exterior edge that does not touch a node:

| Edge orientation at the node | `BC_L` (x = 0) | `BC_R` (x = 1) |
|---|---|---|
| Edge starts at the node (`sign = +1`) | initial state | `rhoB`, `uB`, `pB` |
| Edge ends at the node (`sign = -1`), exterior (`ad = 0`) | `rhoB`, `uB`, `pB` | initial state |
| Edge ends at the node (`sign = -1`), inner (`ad > 0`) | initial state | initial state |

During the time loop, the node-side end of every edge is overwritten by the kinetic node coupling (see [below](#kinetic-node-coupling)). The boundary distributions therefore act only at the free ends of exterior edges.

## Well-prepared initial condition

The solver does not start from an arbitrary state. It starts from a distribution that is already close to the macroscopic coupled state at the nodes.

1. For each edge, it computes the 0th, 1st and 2nd half-range velocity moments of a boundary distribution. Edges that end at a node use `BC_L` over `v > 0`. Edges that start at a node use `BC_R` over `v < 0`.
2. These moments form `g = [rho1; u1; p1]`. The solver passes `g` to [`couplinghf`](coupling-conditions.md), which returns a constant pressure `p_coup` and velocity `u_coup` per edge.
3. The initial density per edge is the mean of the total densities of `BC_L` and `BC_R`:

    ```text
    rho_init = ( integral BC_L dv + integral BC_R dv ) / 2
    ```

4. The initial distribution on all cells of the edge is

    ```text
    f_0(v) = ( rho_init + v*u_coup + 0.5*(v^2 - 1)*(p_coup - rho_init) ) * M(v)
    ```

    The two ghost cells are then set to `BC_L` and `BC_R`.

The kinetic solver always uses `couplinghf` for this step, including when its results are compared with `global_netnondc_m`.

## Discretization

| Quantity | Setting in the code |
|---|---|
| Space | `nx_inner` inner cells on `[0, 1]`, `dx = 1/nx_inner`, one ghost cell at each end (`nx_inner + 2` cells in total) |
| Velocity | `nv` cells on `[-8, 8]` (default `nv = 500`), cell centres `v = -8 + dv/2 : dv : 8 - dv/2` with `dv = 16/nv` |
| Time step | `dt = epsilon * dx / 8` (CFL condition for the largest speed `|v| = 8`). The last step is shortened so that the run ends exactly at `t_end` |
| Transport | First-order upwind, explicit |
| Relaxation | Implicit in `f` |

Because the grid is symmetric around `v = 0`, reversing the order of the positive velocities gives the negative velocities. The node coupling uses this to map `v` to `-v`.

### One time step

```mermaid
flowchart TD
    A[Boundary conditions at the edge ends] --> B[Kinetic node coupling]
    B --> C[Upwind transport on inner cells]
    C --> D[Moments of f and local Maxwellian M_F]
    D --> E[Implicit relaxation step]
    E --> F{10 min wall-clock since last save?}
    F -- yes --> G[Write checkpoint]
    F -- no --> H[Next step]
    G --> H
```

1. **Boundary conditions.** The solver copies the ghost cells from the adjacent inner cell. It then overwrites the incoming velocities with the boundary distributions: `v > 0` at `x = 0` from `BC_L`, and `v < 0` at `x = 1` from `BC_R`.
2. **Node coupling.** At each node, the ghost cells on the node side are replaced as described in the next section.
3. **Transport.** The inner cells are updated with an upwind scheme. For `v > 0` the scheme uses the backward difference, and for `v < 0` it uses the forward difference. Both are scaled by `dt / (epsilon * dx) * v`.
4. **Relaxation.** The solver computes the moments of `f` on the inner cells:

    ```text
    rhoK = integral f dv
    uK   = integral f * v dv
    TK   = integral f * (v^2 - 1) dv
    ```

    From these moments it forms the density, velocity and temperature of `F = M + epsilon*f`:

    ```text
    rhoF = 1 + epsilon*rhoK
    uF   = epsilon*uK / rhoF
    TF   = 1 + epsilon*TK / rhoF - epsilon^2 * uK^2 / rhoF^2
    ```

    It then builds the local Maxwellian:

    ```text
    M_F = rhoF / sqrt(2*pi*TF) * exp(-(v - uF)^2 / (2*TF))
    ```

    The relaxation update treats the `-f` term implicitly and `M_F` explicitly:

    ```text
    f_new = ( f + dt/(epsilon^3*tau) * (M_F - M) ) / ( 1 + dt/(epsilon^2*tau) )
    ```

## Kinetic node coupling

At a node, part of each attached edge's distribution moves towards the node. The coupling collects these incoming parts and redistributes them onto the attached edges as outgoing parts.

Incoming distributions, taken from the inner cell next to the node:

- An edge that starts at the node (`sign = +1`, node at `x = 0`) contributes `f` for `v < 0`.
- An edge that ends at the node (`sign = -1`, node at `x = 1`) contributes `f` for `v > 0`, mirrored to `-v`.

The outgoing distributions are a linear combination of the incoming ones:

```text
f_out = C3 * f_in
```

The results are written into the ghost cell on the node side:

- For an edge that starts at the node, the outgoing distribution, mirrored back, becomes `v > 0` at `x = 0`.
- For an edge that ends at the node, it becomes `v < 0` at `x = 1`.

The other half of the ghost cell is copied from the adjacent inner cell.

The transmission matrix depends only on the example:

=== "Example 0 (two edges)"

    Full transmission: everything that arrives on one edge leaves on the other.

    ```text
    C3 = [ 0  1
           1  0 ]
    ```

=== "Examples 1-5 (three edges per node)"

    Equal split: each outgoing distribution is half of the sum of the incoming distributions on the two other edges.

    ```text
    C3 = 1/2 * [ 0  1  1
                 1  0  1
                 1  1  0 ]
    ```

In both cases, every column of `C3` sums to 1. All incoming mass is passed on to the other edges.

!!! note
    The solver chooses `C3` only by checking `example == 0`. Every other example uses the three-edge equal split. For a node with fewer edges, the solver uses the upper-left block of the matrix. See [Adding a network example](../guides/add-network.md) before you define networks with other node degrees.

## Output

At the end of the run, the solver computes the moments `rhoK`, `uK`, `TK` and `pK = integral f * v^2 dv` on all cells and saves them, together with the run parameters, to `Data/non_kinex<...>.mat`. Every 600 seconds of wall-clock time, it also writes a checkpoint to the same file. The file names, contents and checkpoint mechanism are described in [Output files](../reference/output-files.md) and [kinetic_net_non](../reference/kinetic-net-non.md).

## A deliberately naive reference solver

!!! warning "Slow for small epsilon"
    The solver is implemented in a deliberately naive way so that it gives accurate reference values. It uses explicit upwind transport with a time step proportional to `epsilon * dx` and the full velocity grid. The number of time steps grows like `1/epsilon`, so runs become slow as `epsilon` decreases. The code header notes that a considerably faster approximation is work in progress. For long runs, see [Troubleshooting](../troubleshooting.md) on how to use the periodic checkpoint.

For the macroscopic counterpart of this solver, see [Macroscopic limit and Schwarz iteration](macroscopic-limit.md).
