# Kinetic BGK model and node coupling

`kinetic_net_non` solves a scaled, linearised BGK kinetic equation on every edge of a network and couples the edges at the nodes through a kinetic transmission rule. It is the reference solver against which the diffusion-limit solvers `global_netnondc_hf` and `global_netnondc_m` are compared.

## Purpose

The macroscopic solvers approximate the limit of the kinetic model as the scaling parameter `epsilon` goes to zero. To check that approximation you need a kinetic solution at a small but finite `epsilon`. `kinetic_net_non` provides it. The code describes the implementation as "deliberately naive": it uses explicit upwind transport with a time step proportional to `epsilon*dx` and the full velocity grid, so that the reference values are accurate. As a result, it is slow for small `epsilon`. The source notes that a faster approximation is being worked on.

```matlab
kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)
```

The arguments are described in the [function reference](../reference/functions.md). The network for `example` comes from `setup_network_topology` (see [Network representation](network-topology.md)).

## The equation

The full distribution is written as a perturbation of the standard Maxwellian:

```text
F = M + epsilon * f,        M(v) = exp(-v^2 / 2) / sqrt(2*pi)
```

On each edge the solver evolves the perturbation `f(x, v, t)` according to

```text
df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
```

Here `M[F]` is the local Maxwellian of `F`, `epsilon` is the scaling parameter (Knudsen number), and `tau` is the relaxation parameter. Every edge is the interval `[0, 1]`.

## Discretisation

### Space

Each edge has `nx_inner` inner cells of width `dx = 1/nx_inner`. One ghost cell is added at each end, so the arrays have `nx = nx_inner + 2` rows per edge. The ghost cells carry the boundary data: either the prescribed boundary distribution at an exterior end, or the distribution produced by the node coupling at an end attached to a node.

### Velocity

The velocity variable is discretised with `nv` cells (default 500) on `[-8, 8]`. The grid points are the cell midpoints:

```matlab
dv = 16 / nv;
v  = -8 + dv/2 : dv : 8 - dv/2;
```

The grid is symmetric around zero. The solver relies on this symmetry when it reflects velocities at the nodes (see [Node coupling](#node-coupling)). All moments are midpoint sums over this grid, for example `rho = sum(f) * dv`.

## Boundary and initial data

### Linearised Maxwellian boundary distributions

A macroscopic state `(rho, u, p)` is converted into a kinetic distribution through the linearised Maxwellian

```text
(rho + v*u + 0.5*(v^2 - 1)*(p - rho)) * M(v)
```

The solver builds two such distributions per edge, `BC_L` for the end `x = 0` and `BC_R` for the end `x = 1`:

- The initial state on every edge is `rho0 = 1`, `u0 = 0`, `p0 = 1`.
- At the exterior end of an exterior edge (an edge with `ad = 0` at its node), the boundary state is `(rhoB, uB, pB)` from `setup_network_topology`. If the edge starts at the node (`sign = +1`), this is the end `x = 1`. If the edge ends at the node (`sign = -1`), it is the end `x = 0`.
- All other ends use the initial state. At node-attached ends these values are overwritten by the node coupling in every time step.

### Well-prepared initial condition

The solver does not start from the constant initial state. It starts from a distribution that is already consistent with the macroscopic coupling at the nodes:

1. For each edge it computes the half-range moments (0th, 1st, 2nd) of the boundary distribution that enters the node: velocities `v > 0` of `BC_L` if the edge ends at the node, velocities `v < 0` of `BC_R` if it starts there.
2. It passes these moments to `couplinghf`, which returns a coupled pressure `p_coup` and velocity `u_coup` per edge (see [Macroscopic coupling conditions](coupling-conditions.md)).
3. It sets the density to the mean of the densities of `BC_L` and `BC_R` on that edge.
4. It fills all cells of the edge with the linearised Maxwellian of this density, `u_coup` and `p_coup`. It then sets the left and right ghost cells to `BC_L` and `BC_R`.

## Node coupling

At each node, the part of the distribution that leaves an edge towards the node is redistributed onto the other edges attached to that node. Which velocities leave an edge depends on its orientation:

| Edge orientation at the node | Cell used | Velocities leaving the edge | Ghost cell that receives data |
|---|---|---|---|
| `sign = +1` (edge starts at the node, `x = 0`) | first inner cell | `v < 0` | left ghost cell, `v > 0` |
| `sign = -1` (edge ends at the node, `x = 1`) | last inner cell | `v > 0` | right ghost cell, `v < 0` |

The outgoing values are collected as rows of a matrix `fin`. Values from edges ending at the node are reversed (`fliplr`), so that every row is indexed the same way. On the symmetric grid, this reversal maps `v` to `-v`. The incoming data for each edge are then

```matlab
fout = C3 * fin;
```

and they are written into the ghost cell at the node, again reversed where necessary. The non-incoming velocities of that ghost cell are copied from the neighbouring inner cell.

The transmission matrix `C3` depends only on `example`:

=== "example 0"

    ```matlab
    C3 = ones(2) - eye(2);     % [0 1; 1 0]
    ```

    Two edges meet at the node. Everything that leaves one edge enters the other (full transmission).

=== "example > 0"

    ```matlab
    C3 = (ones(3) - eye(3)) / 2;
    ```

    Three edges meet at each node. The distribution leaving an edge is split equally between the two other edges. Nothing is reflected back onto the edge it came from.

Both matrices have column sums equal to one, so the mass that leaves the edges at a node also enters the edges at that node. The solver uses the block `C3(1:num_edges, 1:num_edges)` for each node, so it assumes that every node in examples 1 to 5 has three edges. See [Adding a network example](../usage/custom-networks.md) for what this means for new networks.

## Time stepping

The time step is fixed by the CFL condition of the transport term with maximal speed `8/epsilon`:

```matlab
dt_kin = epsilon * dx / 8;     % epsilon*dx / max(|v_min|, |v_max|)
```

The last step is shortened so that the run ends exactly at `t_end`. Each step consists of three stages:

```mermaid
flowchart LR
    A[1. Boundary ghost cells] --> B[2. Kinetic node coupling]
    B --> C[3. Upwind transport]
    C --> D[BGK relaxation]
    D --> A
```

1. **Boundary conditions.** Each ghost cell is first set to the value of its neighbouring inner cell (extrapolation). Then the incoming velocities are taken from `BC_L` (left ghost, `v > 0`) and `BC_R` (right ghost, `v < 0`). At exterior ends this imposes the prescribed boundary state.
2. **Node coupling.** At node-attached ends the ghost cells are overwritten with `C3 * fin`, as described above.
3. **Transport and relaxation** on the inner cells of every edge:

    - First-order upwind transport with speed `v/epsilon`. The scheme uses backward differences for `v > 0` and forward differences for `v < 0`.
    - Moments of the transported perturbation: `rhoK = ∫ f`, `uK = ∫ v f`, `TK = ∫ (v^2 - 1) f`.
    - Density, velocity and temperature of the full distribution `F = M + epsilon*f`:

        ```text
        rhoF = 1 + epsilon*rhoK
        uF   = epsilon*uK / rhoF
        TF   = 1 + epsilon*TK/rhoF - epsilon^2*uK^2/rhoF^2
        ```

    - The local Maxwellian `M_F = rhoF/sqrt(2*pi*TF) * exp(-(v - uF)^2 / (2*TF))`.
    - A relaxation step that is implicit in `f`, with `M_F` taken from the transported distribution:

        ```text
        f_new = ( f + dt/(epsilon^3*tau) * (M_F - M) ) / ( 1 + dt/(epsilon^2*tau) )
        ```

        Because the stiff term `-f/(epsilon^2*tau)` is treated implicitly, the relaxation stage does not restrict the time step. The step size is limited only by the transport CFL condition.

!!! note "Cost for small epsilon"
    The number of time steps is about `8 * t_end / (epsilon * dx)`. Halving `epsilon` or `dx` doubles the number of steps, and each step updates all `nx * nv * nE` values. See [Troubleshooting](../troubleshooting.md) for how to deal with long runs.

## Results

At the end of the run, the solver computes the moments of the perturbation `f` on all cells, including the ghost cells:

| Variable | Moment |
|---|---|
| `rhoK` | `∫ f dv` |
| `uK` | `∫ v f dv` |
| `pK` | `∫ v^2 f dv` |
| `TK` | `∫ (v^2 - 1) f dv` |

Each array has `nx_inner + 2` rows (cells) and `nE` columns (edges). The solver saves them to `Data/non_kinex<...>.mat`. While the run is in progress, it also writes a checkpoint to the same file every 600 seconds of wall-clock time. File names and contents are listed in [Output files](../reference/output-files.md). For comparing these moments with the macroscopic solution, see [Comparing kinetic and macroscopic results](../usage/comparing-results.md).
