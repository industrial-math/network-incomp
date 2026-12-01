# Output files

The solvers write their results as MATLAB `.mat` files into the folder `Data/`, relative to the current MATLAB folder. This page lists the file names, the variables in each file and the layout of the arrays.

## Where files are written

Each solver ends with a `save` call to a path that starts with `Data/`. The path is relative, so MATLAB resolves it against the current folder. Run the solvers from `scr/`. The repository already contains `scr/Data/` with the placeholder file `scr/Data/dummy`, which keeps the empty folder under version control.

!!! warning
    If the current folder has no `Data/` subfolder, the `save` call fails at the end of the run and the computed results are lost. See [Troubleshooting](../troubleshooting.md).

The solvers do not check for existing files. A second run with the same parameters overwrites the earlier result.

## Overview

| Solver | File name pattern | Variables |
|---|---|---|
| `kinetic_net_non` | `Data/non_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat` | `example`, `epsilon`, `tau`, `t_end`, `nx_inner`, `nv`, `rhoK`, `uK`, `pK`, `TK` |
| `kinetic_net_non` (checkpoint) | `Data/tempnon_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat`, then moved to the result name | as above, plus `time_kin` |
| `global_netnondc_hf` | `Data/min_non_hfex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>testB.mat` | `example`, `tau`, `t_end`, `nx_inner`, `nv`, `rhoI`, `uI`, `pI`, `z`, `rhoB`, `uB`, `pB` |
| `global_netnondc_m` | `Data/min_non_mex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat` | `example`, `tau`, `t_end`, `nx_inner`, `nv`, `rhoI`, `uI`, `pI`, `z`, `rhoB`, `uB`, `pB` |

The placeholders are the function arguments, converted to text by MATLAB string concatenation. `nv` appears in the name even when you rely on its default value of 500.

For example, these calls:

```matlab
kinetic_net_non(1, 0.01, 1, 0.5, 100)
global_netnondc_hf(1, 1, 0.5, 100)
global_netnondc_m(1, 1, 0.5, 100)
```

write these files:

```text
Data/non_kinex1t0.5eps0.01tau1nx100nv500.mat
Data/min_non_hfex1t0.5tau1nx100nv500testB.mat
Data/min_non_mex1t0.5tau1nx100nv500.mat
```

## Array layout

All field arrays (`rhoK`, `uK`, `pK`, `TK`, `rhoI`, `uI`, `pI`, `z`) have size `(nx_inner + 2) × nE`:

Rows
:   Grid cells along the edge. Row 1 is the ghost cell at the end `x = 0`. Rows `2` to `nx_inner + 1` are the inner cells, ordered from `x = 0` to `x = 1`. The last row is the ghost cell at `x = 1`. Every edge is the interval `[0, 1]` with `nx_inner` inner cells of width `1/nx_inner`.

Columns
:   Edges, numbered as in `setup_network_topology`. The direction from `x = 0` to `x = 1` follows the edge orientation given by `N{iN}.sign` (see [Network representation](../concepts/network-topology.md)).

To get only the inner cells of edge `iE`, use `A(2:end-1, iE)`.

Kinetic and macroscopic results with the same `example` and `nx_inner` use the same grid, so you can compare them row by row. See [Comparing kinetic and macroscopic results](../usage/comparing-results.md).

## Kinetic solver: `non_kinex...mat`

`kinetic_net_non` saves the input parameters and four velocity moments of the perturbation `f` (where `F = M + epsilon*f`) in every cell, including the ghost cells. With the velocity grid `v` on `[-8, 8]` and cell width `dv`:

| Variable | Computed as | Meaning |
|---|---|---|
| `rhoK` | `sum(f, 2) * dv` | zeroth moment of `f` |
| `uK` | `sum(f .* v, 2) * dv` | first moment of `f` |
| `pK` | `sum(f .* v.^2, 2) * dv` | second moment of `f` |
| `TK` | `sum(f .* (v.^2 - 1), 2) * dv` | moment of `f` with `v.^2 - 1` |
| `example`, `epsilon`, `tau`, `t_end`, `nx_inner`, `nv` | | the arguments of the run |

These are moments of the perturbation `f`, not of the full distribution `F`.

### Checkpoints

During the time loop, `kinetic_net_non` writes a checkpoint when more than 600 seconds of wall-clock time have passed since the last one. It prints

```text
Saving checkpoint at simulation time: <time_kin>...
```

and then:

1. computes `rhoK`, `uK`, `pK` and `TK` from the current `f`,
2. saves them, together with the parameters and the current simulation time `time_kin`, to `Data/tempnon_kinex...mat`,
3. moves this temporary file over the result file `Data/non_kinex...mat` with `movefile(..., 'f')`.

The result file therefore always holds either the latest checkpoint or the final result. Writing to a temporary file first means an interruption during `save` does not damage the previous checkpoint.

The final `save` at the end of the run does not include `time_kin`. If a loaded file contains `time_kin`, it is a checkpoint from an unfinished or interrupted run, and `time_kin` is the simulation time it belongs to:

```matlab
K = load("Data/non_kinex1t0.5eps0.01tau1nx100nv500.mat");
if isfield(K, "time_kin")
    fprintf("Checkpoint at t = %f of t_end = %f\n", K.time_kin, K.t_end);
end
```

## Macroscopic solvers: `min_non_hfex...testB.mat` and `min_non_mex...mat`

`global_netnondc_hf` and `global_netnondc_m` save the same set of variables. Only the file names differ: the half-moment solver uses the prefix `min_non_hfex` and the suffix `testB`, the Maxwellian solver uses the prefix `min_non_mex` and no suffix.

| Variable | Size | Content |
|---|---|---|
| `z` | `(nx_inner + 2) × nE` | solution `z = p - a^2*rho` of the convection-diffusion equation at `t_end`, with `a = sqrt(3)` |
| `rhoI` | `(nx_inner + 2) × nE` | density recovered from `z` as `(pI - z) / a^2` |
| `pI` | `(nx_inner + 2) × nE` | coupled pressure from `couplinghf` or `couplingm`, constant along each edge |
| `uI` | `(nx_inner + 2) × nE` | coupled velocity from `couplinghf` or `couplingm`, constant along each edge |
| `rhoB`, `uB`, `pB` | `1 × nE` | boundary states of the network example, as returned by `setup_network_topology` |
| `example`, `tau`, `t_end`, `nx_inner`, `nv` | scalars | the arguments of the run |

`pI` and `uI` are set once from the coupling conditions and do not change during the time loop, so every row of a column holds the same value. `rhoB`, `uB` and `pB` contain an entry for every edge, but only the entries of exterior edges are used; see [Network examples](network-examples.md).

To load a result and plot the density on the inner cells of edge 1:

```matlab
R = load("Data/min_non_hfex1t0.5tau1nx100nv500testB.mat");
plot(R.rhoI(2:end-1, 1))
```
