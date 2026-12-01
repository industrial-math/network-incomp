# Output files

The three solvers write their results as MATLAB `.mat` files into the folder `Data/`. This page lists the file names, the variables in each file, and the layout of the arrays.

## Overview

| Written by | File | When |
|---|---|---|
| [`kinetic_net_non`](kinetic-net-non.md) | `Data/non_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat` | At the end of the run, and as a checkpoint every 600 s of wall-clock time |
| [`kinetic_net_non`](kinetic-net-non.md) | `Data/tempnon_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat` | Briefly during each checkpoint, then renamed to the file above |
| [`global_netnondc_hf`](global-netnondc-hf.md) | `Data/min_non_hfex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>testB.mat` | At the end of the run |
| [`global_netnondc_m`](global-netnondc-m.md) | `Data/min_non_mex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat` | At the end of the run |

`Data/` is a relative path. MATLAB must run in `scr/`, where the folder `Data/` exists in the repository. If MATLAB runs anywhere else, `save` fails at the end of the run. See [Installation and requirements](../getting-started/index.md) and [Troubleshooting](../troubleshooting.md).

## File names

Each file name is built by appending the function arguments, converted to text by MATLAB, to a fixed prefix. The default `nv = 500` is also part of the name. Here are some example calls and the files they write:

| Call | File |
|---|---|
| `kinetic_net_non(1, 0.01, 1, 0.5, 100)` | `Data/non_kinex1t0.5eps0.01tau1nx100nv500.mat` |
| `global_netnondc_hf(1, 1, 0.5, 100)` | `Data/min_non_hfex1t0.5tau1nx100nv500testB.mat` |
| `global_netnondc_m(1, 1, 0.5, 100)` | `Data/min_non_mex1t0.5tau1nx100nv500.mat` |

The macroscopic files have no `eps` part, because these solvers take no `epsilon` argument. Their names still include `nv`. The velocity grid is used to compute the half-range moments for the coupling step.

## Array layout

All per-edge arrays use the same layout:

- One row per grid cell, `nx_inner + 2` rows in total. Row `1` and row `end` are the ghost cells at `x = 0` and `x = 1`. Rows `2 : nx_inner+1` are the inner cells. Each edge is the interval `[0, 1]` with cell width `dx = 1/nx_inner`.
- One column per edge, `nE` columns in total. Column `iE` belongs to edge `iE` as defined in [`setup_network_topology`](setup-network-topology.md).

To select the inner cells of a loaded file, use this pattern:

```matlab
S = load("Data/non_kinex1t0.5eps0.01tau1nx100nv500.mat");
inner = 2 : S.nx_inner + 1;
plot(S.rhoK(inner, 1))   % inner cells of edge 1
```

## Kinetic reference: `non_kinex...mat`

[`kinetic_net_non`](kinetic-net-non.md) writes this file. It stores velocity moments of the perturbation `f` (where `F = M + epsilon*f`). The moments are taken over the velocity grid on all rows, including the ghost cells.

| Variable | Shape | Content |
|---|---|---|
| `example` | scalar | Network example ID |
| `epsilon` | scalar | Scaling parameter |
| `tau` | scalar | Relaxation parameter |
| `t_end` | scalar | Final time |
| `nx_inner` | scalar | Number of inner cells per edge |
| `nv` | scalar | Number of velocity cells |
| `rhoK` | `(nx_inner+2) x nE` | `sum(f) * dv`, zeroth moment of `f` |
| `uK` | `(nx_inner+2) x nE` | `sum(f .* v) * dv`, first moment of `f` |
| `pK` | `(nx_inner+2) x nE` | `sum(f .* v.^2) * dv`, second moment of `f` |
| `TK` | `(nx_inner+2) x nE` | `sum(f .* (v.^2 - 1)) * dv` |

The time loop shortens the last step so that the run ends exactly at `t_end`.

### Checkpoints

While the run is in progress, the solver writes a checkpoint every 600 seconds of wall-clock time. It first saves to `Data/tempnon_kinex<...>.mat` and then moves that file onto the final name `Data/non_kinex<...>.mat`, overwriting any existing file. The temporary file therefore exists only for a moment.

A checkpoint contains the same variables as the final file plus `time_kin`, the simulation time.[^time] The final save replaces the file without `time_kin`. If a loaded file contains `time_kin`, it is a checkpoint from a run that has not finished or that was interrupted:

```matlab
S = load("Data/non_kinex1t0.5eps0.01tau1nx100nv500.mat");
if isfield(S, "time_kin")
    fprintf("Checkpoint at simulation time %f of %f\n", S.time_kin, S.t_end);
end
```

The console prints `Saving checkpoint at simulation time: ...` each time a checkpoint is written.

[^time]: `time_kin` is saved before it is advanced by the current time step. The saved moments therefore lie one kinetic time step `dt = epsilon*dx/8` later than `time_kin`.

## Macroscopic limit: `min_non_hfex...testB.mat` and `min_non_mex...mat`

[`global_netnondc_hf`](global-netnondc-hf.md) and [`global_netnondc_m`](global-netnondc-m.md) save the same variables. They differ only in the file name.

| Variable | Shape | Content |
|---|---|---|
| `example` | scalar | Network example ID |
| `tau` | scalar | Diffusion coefficient |
| `t_end` | scalar | Final time argument |
| `nx_inner` | scalar | Number of inner cells per edge |
| `nv` | scalar | Number of velocity cells |
| `rhoI` | `(nx_inner+2) x nE` | Density, recovered as `(pI - z) / a^2` with `a = sqrt(3)` |
| `uI` | `(nx_inner+2) x nE` | Velocity from the coupling step, constant in each column |
| `pI` | `(nx_inner+2) x nE` | Pressure from the coupling step, constant in each column |
| `z` | `(nx_inner+2) x nE` | Solution `z = p - a^2*rho` of the convection-diffusion equation |
| `rhoB` | `1 x nE` | Boundary densities from `setup_network_topology` |
| `uB` | `1 x nE` | Boundary velocities from `setup_network_topology` |
| `pB` | `1 x nE` | Boundary pressures from `setup_network_topology` |

These solvers use the time step `dt = dx` and perform `round(t_end/dx)` steps. The saved state is therefore at time `round(t_end/dx) * dx`. This time can differ slightly from `t_end` when `t_end` is not a multiple of `dx`. See [Macroscopic limit and Schwarz iteration](../concepts/macroscopic-limit.md).

!!! note
    In `rhoB`, `uB` and `pB`, only the entries for exterior edges are used. See [`setup_network_topology`](setup-network-topology.md) for which entries each example uses.

## Overwriting

Every `save` call replaces an existing file of the same name. If you repeat a run with the same arguments, the earlier result is overwritten without warning. The hf and m solvers use different prefixes, so they never overwrite each other's files. The kinetic solver overwrites its own checkpoints with each new checkpoint and finally with the complete result.

To keep a result, rename or copy the file before you start another run with the same parameters.

## No configuration files or environment variables

The code writes only the files listed above. It reads no configuration files, no environment variables and no data files. Every setting is one of the following:

- a function argument (`example`, `epsilon`, `tau`, `t_end`, `nx_inner`, `nv`), or
- a constant in the code, such as the velocity range `[-8, 8]`, the checkpoint interval of 600 s, `a = sqrt(3)`, `delta_2`, and the Schwarz and optimizer tolerances.

The network examples are also defined in code, in [`setup_network_topology`](setup-network-topology.md). To change a constant or add a network, you edit the corresponding `.m` file. See [Adding a network example](../guides/add-network.md).
