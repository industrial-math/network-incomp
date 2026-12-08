# kinetic_net_non

`kinetic_net_non` solves the scaled kinetic BGK model on a network and saves the velocity moments of the solution to a `.mat` file. It is the reference solver for the diffusion-limit solvers [global_netnondc_hf](global-netnondc-hf.md) and [global_netnondc_m](global-netnondc-m.md).

## What it computes

On every edge of the network, the function evolves the perturbation `f` of the distribution `F = M + epsilon*f`, where `M` is the standard Maxwellian:

```text
df/dt + v/epsilon * df/dx = ( (M[F] - M)/epsilon - f ) / (epsilon^2 * tau)
```

At the nodes, kinetic coupling conditions connect the edges. At the exterior edge ends, boundary distributions are built from the boundary states of the chosen network. For the numerical method, see [Kinetic reference solver](../concepts/kinetic-solver.md).

!!! note "Deliberately naive"
    The solver uses explicit first-order upwind transport with a time step proportional to `epsilon*dx` on the full velocity grid. This gives accurate reference values, but runs become slow for small `epsilon`. The source states that a considerably faster approximation will be added to the repository (work in progress).

## Signature

```matlab
kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)
```

The function returns no output arguments. All results are written to a file in `Data/`, so run it from the `src/` folder (see [Getting started](../getting-started/index.md)).

## Arguments

| Argument | Type | Default | Meaning |
|---|---|---|---|
| `example` | scalar double | required | ID of the network topology, passed to `setup_network_topology`. See [Network examples](../reference/examples.md). |
| `epsilon` | scalar double | required | Scaling parameter (Knudsen number). |
| `tau` | scalar double | required | Relaxation parameter. |
| `t_end` | scalar double | required | Final time. |
| `nx_inner` | scalar double | required | Number of inner grid cells per edge. Every edge is the interval [0, 1], so `dx = 1/nx_inner`. |
| `nv` | | `500` | Number of velocity cells on [-8, 8]. |

Notes on the arguments:

`example`
:   Unlike the macroscopic solvers, `kinetic_net_non` also handles example `0` (two edges at one node). For example 0, the kinetic node rule transmits fully from one edge to the other. For all other examples, it splits the incoming distribution equally between the other two edges. See [Coupling conditions](../concepts/coupling-conditions.md).

`nx_inner`
:   One ghost cell is added at each edge end, so the arrays have `nx = nx_inner + 2` rows.

`nv`
:   The velocity grid uses cell midpoints `v = -8 + dv/2 : dv : 8 - dv/2` with `dv = 16/nv`.

`epsilon`
:   The time step is `dt = epsilon*dx/8`, the CFL condition of the explicit transport step for the largest speed 8. The last step is shortened so that the run ends exactly at `t_end`. The number of time steps is therefore roughly `8 * t_end * nx_inner / epsilon`.

## Dependencies

- `setup_network_topology.m`: the network and the boundary states `pB`, `uB`, `rhoB`.
- `couplinghf.m`: the coupled pressure and velocity per edge, used to build a well-prepared initial distribution.

## Output file

When the run finishes, the results are saved to:

```text
Data/non_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat
```

The numbers are inserted with MATLAB's string conversion. For example,

```matlab
kinetic_net_non(1, 0.1, 1, 0.5, 100)
```

writes `Data/non_kinex1t0.5eps0.1tau1nx100nv500.mat`.

### Stored variables

| Variable | Shape | Content |
|---|---|---|
| `example`, `epsilon`, `tau`, `t_end`, `nx_inner`, `nv` | scalars | The input arguments of the run. |
| `rhoK` | `nx` × `nE` | Zeroth moment of `f`: `sum(f, v) * dv`. |
| `uK` | `nx` × `nE` | First moment of `f`: `sum(f .* v) * dv`. |
| `pK` | `nx` × `nE` | Second moment of `f`: `sum(f .* v.^2) * dv`. |
| `TK` | `nx` × `nE` | Moment of `f` with `v.^2 - 1`: `sum(f .* (v.^2 - 1)) * dv`. |

Each column belongs to one edge. Row 1 and row `nx` are the ghost cells at `x = 0` and `x = 1`, and rows `2:nx-1` are the inner cells. All four moments are moments of the perturbation `f`, not of the full distribution `F`.

A minimal way to inspect the result:

```matlab
load("Data/non_kinex1t0.5eps0.1tau1nx100nv500.mat")
plot(rhoK(2:end-1, :))          % inner cells, one line per edge
legend("edge " + (1:size(rhoK, 2)))
```

For all output files of the repository, see [Output files](../reference/output-files.md).

## Checkpoints

Long runs write a checkpoint about every 10 minutes of wall-clock time (`save_interval_seconds = 600`). The elapsed time is checked after each time step. When more than 600 seconds have passed since the last save, the function:

1. prints `Saving checkpoint at simulation time: <time>...`,
2. computes `rhoK`, `uK`, `pK` and `TK` from the current `f`, including the ghost cells,
3. saves them to the temporary file `Data/tempnon_kinex<...>.mat`, which has the same name pattern as the final file,
4. moves the temporary file over the final output file with `movefile(..., 'f')`.

Because the file is written to a temporary name first and then moved, the output file always holds a complete checkpoint, even if the run is interrupted while saving.

A checkpoint file contains the same variables as the final file, plus `time_kin`, the simulation time of the checkpoint. The final save at `t_end` overwrites the checkpoint and does not include `time_kin`. To tell a checkpoint from a finished result, check whether `time_kin` is present:

```matlab
s = load("Data/non_kinex1t0.5eps0.1tau1nx100nv500.mat");
isfield(s, "time_kin")   % true: checkpoint, false: finished run
```

!!! note
    `time_kin` is stored before it is advanced by the current step. It is therefore the time at the start of the step whose result is saved.

The function has no option to restart from a checkpoint. A checkpoint keeps intermediate results available if a run is stopped before `t_end`.

## Console output

Apart from the checkpoint messages, the function prints nothing during the run.

## See also

- [Kinetic reference solver](../concepts/kinetic-solver.md): the numerical method in detail.
- [Running the solvers](index.md): comparison with the macroscopic solvers.
- [Troubleshooting](../troubleshooting.md): slow runs for small `epsilon` and save errors when `Data/` is missing.
