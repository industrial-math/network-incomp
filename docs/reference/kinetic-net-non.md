# kinetic_net_non

`kinetic_net_non` is the kinetic reference solver. It solves the scaled BGK equation on every edge of a network with kinetic coupling conditions at the nodes, and saves the velocity moments of the solution to a `.mat` file in `Data/`.

## Signature

```matlab
kinetic_net_non(example, epsilon, tau, t_end, nx_inner)
kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)
```

The function has no return value. All results go to a file (see [Output](#output)).

On each edge it solves for the perturbation `f` of the distribution `F = M + epsilon*f`:

```text
df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
```

Here `M` is the standard Maxwellian and `M[F]` is the local Maxwellian of `F`. The model is described in [Kinetic BGK model and reference solver](../concepts/kinetic-model.md).

!!! warning "Run from `scr/`"
    The output path `Data/...` is relative. Call the function with `scr/` as the current folder, otherwise `save` fails because `Data/` does not exist. See [Installation and requirements](../getting-started/index.md).

## Arguments

| Argument | Validation | Default | Meaning |
|---|---|---|---|
| `example` | `(1,1) double` | required | ID of the network topology, passed to [`setup_network_topology`](setup-network-topology.md). |
| `epsilon` | `(1,1) double` | required | Scaling parameter (Knudsen number). |
| `tau` | `(1,1) double` | required | Relaxation parameter. |
| `t_end` | `(1,1) double` | required | Final time. |
| `nx_inner` | `(1,1) double` | required | Number of inner grid cells per edge. Every edge is the interval [0, 1]. |
| `nv` | none | `500` | Number of velocity cells on [-8, 8]. |

The first five arguments must be scalars. MATLAB rejects other sizes with an argument validation error before the solver starts. `nv` has a default value but no size or class validation.

## Supported examples

All examples defined in `setup_network_topology` can be used: `0`, `1`, `2`, `3`, `4` and `5`. Any other value stops with the error `Unknown example. Choose 0, 1, 2, 3, 4 or 5.` See [Networks, edges and nodes](../concepts/network-topology.md) for the topologies.

The kinetic transmission matrix `C3` at the nodes depends on the example:

| `example` | `C3` | Effect |
|---|---|---|
| `0` | `ones(2) - eye(2)` | Two edges, full transmission: what leaves one edge enters the other. |
| any other | `(ones(3) - eye(3)) / 2` | Three edges, equal split: what leaves one edge goes in equal halves into the other two. |

Unlike the macroscopic solvers, `kinetic_net_non` accepts `example = 0`.

## Fixed internal settings

These values are constants in the code and cannot be changed through arguments.

| Setting | Value |
|---|---|
| Spatial domain per edge | [0, 1] |
| Ghost cells | one at each edge end (`nbc = 1`) |
| Cells per edge including ghost cells | `nx = nx_inner + 2` |
| Grid spacing | `dx = 1 / nx_inner` |
| Velocity range | [-8, 8] |
| Velocity spacing | `dv = 16 / nv` |
| Velocity nodes | cell midpoints `-8 + dv/2 : dv : 8 - dv/2` (symmetric around 0) |
| Time step (CFL) | `dt_kin = epsilon * dx / 8`. The last step is shortened so the run ends exactly at `t_end`. |
| Initial state on every edge | `rho = 1`, `u = 0`, `p = 1` |
| Checkpoint interval | 600 s of wall-clock time |

With this time step a run needs about `8 * t_end * nx_inner / epsilon` steps. Each step loops over all edges, cells and velocities.

!!! note "Deliberately slow"
    The solver uses explicit upwind transport with `dt` proportional to `epsilon*dx` on the full velocity grid. This naive approach gives accurate reference values, but it is slow for small `epsilon`. The header comment states that a considerably faster approximation will be added to the repository.

## What the function does

1. **Topology and boundary data.** Calls `setup_network_topology(example)`. From the boundary data `pB`, `uB`, `rhoB` and the initial state it builds the linearized boundary distributions `(rho + u*v + 0.5*(v.^2 - 1)*(p - rho)) .* M` for the left (`BC_L`) and right (`BC_R`) end of every edge. Which end gets the boundary data depends on the edge orientation at each node.
2. **Well-prepared initial condition.** Computes the 0th, 1st and 2nd half-range moments of the distributions entering the nodes and passes `g = [rho1; u1; p1]` to [`couplinghf`](coupling-functions.md). The returned per-edge pressure and velocity, together with the mean of the left and right boundary densities, define the initial distribution on the inner cells. The ghost cells start from `BC_L` and `BC_R`.
3. **Time loop.** Each step until `t_end` does the following:
    1. *Boundary conditions:* in the ghost cells, the incoming velocities are taken from `BC_L` (`v > 0`, at `x = 0`) and `BC_R` (`v < 0`, at `x = 1`). The outgoing velocities are extrapolated from the adjacent inner cell.
    2. *Node coupling:* at every node, the distributions leaving the attached edges are collected and multiplied by `C3`. The result is written into the ghost cells of the attached edges as incoming data. `fliplr` maps `v` to `-v` on the symmetric velocity grid.
    3. *Transport and relaxation:* first-order upwind transport on the inner cells. Then a relaxation step that is implicit in `f`, using the local Maxwellian of `F = M + epsilon*f`.
4. **Output.** Computes the moments on all cells and saves them.

The details are explained in [Kinetic BGK model and reference solver](../concepts/kinetic-model.md).

## Output

### File name

```text
Data/non_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat
```

The numbers are inserted with MATLAB's string conversion. For example, the call

```matlab
kinetic_net_non(1, 0.1, 1, 0.5, 50)
```

writes `Data/non_kinex1t0.5eps0.1tau1nx50nv500.mat`. An existing file with the same name is overwritten. All files are listed in [Output files](output-files.md).

### Saved variables

| Variable | Shape | Content |
|---|---|---|
| `example`, `epsilon`, `tau`, `t_end`, `nx_inner`, `nv` | scalar | The input arguments (`nv` after applying the default). |
| `rhoK` | `nx_inner+2` × `nE` | Density moment of the perturbation: sum of `f` times `dv` |
| `uK` | `nx_inner+2` × `nE` | First moment: sum of `f .* v` times `dv` |
| `pK` | `nx_inner+2` × `nE` | Second moment: sum of `f .* v.^2` times `dv` |
| `TK` | `nx_inner+2` × `nE` | Sum of `f .* (v.^2 - 1)` times `dv` |

Rows are grid cells and columns are edges. Row 1 and the last row are the ghost cells at `x = 0` and `x = 1`. The inner cells are rows `2` to `nx_inner+1`. The moments are those of the perturbation `f`, not of the full distribution `F`.

## Checkpoints

At the end of each time step, the solver checks whether more than 600 seconds of wall-clock time have passed since the last checkpoint. If so, it:

1. prints `Saving checkpoint at simulation time: <time_kin>...`,
2. computes `rhoK`, `uK`, `TK` and `pK` on all cells from the current `f`,
3. saves them to the temporary file `Data/tempnon_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat`,
4. moves the temporary file onto the final file name with `movefile(..., 'f')`.

Writing to a temporary file first means the final file name always holds a complete checkpoint.

A checkpoint file contains the same variables as the final file plus `time_kin`, the simulation time. `time_kin` is saved before it is advanced by the current step, so it lags the stored moments by one time step `dt_kin`. When the run finishes, the final save overwrites the checkpoint, and the final file contains no `time_kin`.

To check whether a file is a checkpoint or a finished run, look for `time_kin`:

```matlab
S = load("Data/non_kinex1t0.5eps0.1tau1nx50nv500.mat");
if isfield(S, "time_kin")
    fprintf("Checkpoint at t = %g of %g\n", S.time_kin, S.t_end);
end
```

See [Troubleshooting](../troubleshooting.md) for recovering partial results from long runs.

## Console output

Checkpoint messages are the only console output. The per-step time printout is commented out in the code.

## Dependencies

- [`setup_network_topology`](setup-network-topology.md): network topology and boundary data.
- [`couplinghf`](coupling-functions.md): coupled pressure and velocity for the well-prepared initial condition.
