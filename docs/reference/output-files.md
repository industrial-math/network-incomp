# Output files

The four solvers write their results as MATLAB `.mat` files into the `Data/` folder, relative to the current MATLAB folder. This page lists every file the code writes, how the file names are built, and the variables and array shapes stored in each file.

## The `Data/` folder

All `save` calls in the solvers use paths that start with `Data/`, for example `"Data/non_kinex" + ...`. These paths are relative, so they resolve against MATLAB's current folder. The repository provides the folder as `scr/Data/`, which contains only a placeholder file named `dummy` so that the folder exists in the repository.

Run the solvers with `scr/` as the current MATLAB folder:

```matlab
cd path/to/network-incomp/scr
```

!!! warning
    If no `Data/` folder exists in the current folder, the `save` call at the end of a run fails. For the kinetic solver, this happens at the first checkpoint or at the end of the run. See [Troubleshooting](../troubleshooting.md).

## Overview

| Solver | File name pattern | Written |
|---|---|---|
| [`kinetic_net_non`](../usage/kinetic-net-non.md) | `Data/non_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat` | at the end of the run, and as a checkpoint during the run |
| [`kinetic_net_non`](../usage/kinetic-net-non.md) (temporary) | `Data/tempnon_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat` | briefly at each checkpoint, then renamed |
| [`global_netnondc_hf`](../usage/global-netnondc-hf.md) | `Data/min_non_hfex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>testB.mat` | at the end of the run |
| [`global_netnondc_m`](../usage/global-netnondc-m.md) | `Data/min_non_mex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat` | at the end of the run |
| `ex0_netnondc_hf` | `Data/non_hfex0t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat` | at the end of the run |

## File names

Each file name is built by concatenating MATLAB strings with the numeric input arguments. MATLAB converts each number to its text form, so decimal points appear in the file name. For example:

```matlab
global_netnondc_hf(1, 0.1, 1, 100)
% writes Data/min_non_hfex1t1tau0.1nx100nv500testB.mat
```

The default `nv = 500` also appears in the name when you do not pass `nv`.

A run with the same arguments produces the same file name. The new file replaces the old one without warning. The two macroscopic solvers use different prefixes (`min_non_hfex` and `min_non_mex`), so their results do not overwrite each other.

## Array shapes

All field arrays have one row per grid cell including ghost cells and one column per edge:

- **Rows:** `nx = nx_inner + 2`. Row `1` is the ghost cell at the edge end `x = 0`. Row `nx` is the ghost cell at the edge end `x = 1`. Rows `2:nx-1` are the `nx_inner` inner cells of width `dx = 1/nx_inner`. Every edge is parametrised on `[0, 1]`.
- **Columns:** `nE`, the number of edges of the chosen network. Column `iE` belongs to edge `iE` as numbered in [setup_network_topology](../concepts/network-topology.md).

To keep only the inner cells of an edge, index rows `2:end-1`:

```matlab
S = load("Data/min_non_hfex1t1tau0.1nx100nv500testB.mat");
size(S.rhoI)                 % [nx_inner + 2, nE]
rho_edge1 = S.rhoI(2:end-1, 1);
```

## Kinetic solver: `non_kinex...mat`

`kinetic_net_non` writes this file at the end of the run. The moments are computed from the perturbation `f` of the distribution `F = M + epsilon*f`, over all rows including the ghost cells.

| Variable | Size | Content |
|---|---|---|
| `rhoK` | `nx × nE` | zeroth moment of `f`: `sum(f, 2) * dv` |
| `uK` | `nx × nE` | first moment of `f`: `sum(f .* v, 2) * dv` |
| `pK` | `nx × nE` | second moment of `f`: `sum(f .* v.^2, 2) * dv` |
| `TK` | `nx × nE` | moment of `f` with weight `v.^2 - 1`: `sum(f .* (v.^2 - 1), 2) * dv` |
| `example` | scalar | network ID |
| `epsilon` | scalar | scaling parameter |
| `tau` | scalar | relaxation parameter |
| `t_end` | scalar | final time |
| `nx_inner` | scalar | number of inner cells per edge |
| `nv` | scalar | number of velocity cells |

### Checkpoints

A kinetic run can take a long time, so the solver writes a checkpoint when more than 600 seconds of wall-clock time have passed since the last checkpoint or since the start of the run. At each checkpoint it:

1. Prints `Saving checkpoint at simulation time: ...`.
2. Computes `rhoK`, `uK`, `TK`, `pK` from the current `f`.
3. Saves them to the temporary file `Data/tempnon_kinex...mat`.
4. Moves the temporary file over the final file name `Data/non_kinex...mat` with `movefile(..., 'f')`.

Because the checkpoint is written under a temporary name first, the final file name never holds a partly written file.

A checkpoint file contains the same variables as the final file, plus `time_kin`, the simulation time at which the checkpoint was written. The final save at the end of the run does not store `time_kin`. This tells you whether a `non_kinex...mat` file is an intermediate checkpoint or a finished result:

```matlab
S = load("Data/non_kinex1t1eps0.01tau1nx100nv500.mat");
if isfield(S, "time_kin")
    fprintf("Checkpoint at t = %g of %g\n", S.time_kin, S.t_end);
end
```

!!! note
    While a kinetic run is in progress, `Data/non_kinex...mat` holds the latest checkpoint. When the run finishes, the final save replaces it.

## Macroscopic solvers: `min_non_hfex...testB.mat` and `min_non_mex...mat`

`global_netnondc_hf` and `global_netnondc_m` store the same set of variables. They differ only in the file name and in how the coupled values were computed. See [Coupling conditions](../concepts/coupling-conditions.md).

`ex0_netnondc_hf` writes `Data/non_hfex0t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat`, which stores the same variables. In this file, `example` is 0.

| Variable | Size | Content |
|---|---|---|
| `rhoI` | `nx × nE` | density at the final time, recovered as `(pI - z) / a^2` with `a = sqrt(3)` |
| `z` | `nx × nE` | solution of the convection-diffusion equation, `z = p - a^2*rho` |
| `pI` | `nx × nE` | pressure from the node coupling, constant along each edge |
| `uI` | `nx × nE` | velocity from the node coupling, constant along each edge |
| `rhoB` | `1 × nE` | boundary densities from `setup_network_topology` |
| `uB` | `1 × nE` | boundary velocities from `setup_network_topology` |
| `pB` | `1 × nE` | boundary pressures from `setup_network_topology` |
| `example` | scalar | network ID |
| `tau` | scalar | diffusion coefficient |
| `t_end` | scalar | final time |
| `nx_inner` | scalar | number of inner cells per edge |
| `nv` | scalar | number of velocity cells used for the half-range moments |

`pI` and `uI` are computed once before the time loop. Each column repeats the coupled value of that edge in every row. The solver stores only the state at the final time, not a time history.

In `rhoB`, `uB` and `pB`, only the entries at exterior edge ends are used. The other entries are placeholders. See [Network examples](examples.md).
