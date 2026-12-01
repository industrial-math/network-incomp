# Comparing kinetic and macroscopic results

This page shows how to run the kinetic reference solver and a diffusion-limit solver with matching parameters, load the saved `.mat` files, and compare the density and pressure on the same grid. The kinetic solver `kinetic_net_non` is the reference for the macroscopic solvers `global_netnondc_hf` and `global_netnondc_m`.

## What can be compared

All three solvers use the same spatial grid. Every edge is the interval [0, 1], split into `nx_inner` inner cells of width `dx = 1/nx_inner`, with one ghost cell at each end. Each saved field is therefore an array with `nx_inner + 2` rows (cells, ghost cells included) and one column per edge.

The solvers save these variables:

| Variable | `kinetic_net_non` | `global_netnondc_hf` / `global_netnondc_m` | Size |
|---|---|---|---|
| `example`, `tau`, `t_end`, `nx_inner`, `nv` | yes | yes | scalar |
| `epsilon` | yes | no | scalar |
| `rhoK`, `uK`, `pK`, `TK` | yes | no | `(nx_inner+2) × nE` |
| `rhoI`, `uI`, `pI`, `z` | no | yes | `(nx_inner+2) × nE` |
| `rhoB`, `uB`, `pB` | no | yes | `1 × nE` |

The kinetic moments are computed from the perturbation `f` of the distribution `F = M + epsilon*f`:

- `rhoK`: zeroth moment of `f`
- `uK`: first moment, `sum(f .* v) * dv`
- `pK`: second moment, `sum(f .* v.^2) * dv`
- `TK`: `sum(f .* (v.^2 - 1)) * dv`

The macroscopic density `rhoI` is recovered from the solution `z` of the diffusion-limit equation as `rhoI = (pI - z) / a^2` with `a = sqrt(3)`. `pI` and `uI` are the coupled pressure and velocity from the node coupling (`couplinghf` or `couplingm`). They are constant along each edge, because the solvers fill all rows of `pI` and `uI` with one value per edge.

The natural comparisons are therefore:

- `rhoK` with `rhoI` (density along each edge)
- `pK` with `pI` (pressure; `pI` is constant per edge)

See [Kinetic BGK model and node coupling](../concepts/kinetic-model.md) and [Diffusion-limit solver and Schwarz iteration](../concepts/diffusion-limit-solver.md) for the models behind these quantities.

!!! warning "Only examples 1 to 5"
    The macroscopic solvers support only `example > 0`. Example 0 (two edges) can be run with `kinetic_net_non`, but there is no macroscopic result to compare it with. See [Network examples](../reference/network-examples.md).

## Choosing matching parameters

Pass the same values of `example`, `tau`, `t_end`, `nx_inner` and `nv` to all solvers you want to compare.

`example`
:   Selects the network in `setup_network_topology`. It must be the same so that the edge columns refer to the same edges.

`nx_inner`
:   Sets the grid. With the same value, row `k` of every array refers to the same cell.

`tau`
:   Called the relaxation parameter in `kinetic_net_non` and the diffusion coefficient in the macroscopic solvers. Use the same value.

`t_end`
:   The final time. The kinetic solver shortens its last step so that it ends exactly at `t_end`. The macroscopic solvers use the fixed time step `dt = dx = 1/nx_inner` and run `round(t_end/dx)` steps. Choose `t_end` as a multiple of `1/nx_inner` so that both solvers end at the same time.

`nv`
:   Number of velocity cells on [-8, 8]. It defaults to 500 in all three solvers. The macroscopic solvers use it for the half-range moments of the boundary distributions, and it is part of every file name.

`epsilon`
:   Only the kinetic solver takes `epsilon`. The macroscopic result is the limit `epsilon → 0`, so the kinetic result should approach it as `epsilon` decreases.

!!! note "Run time of the kinetic solver"
    The kinetic time step is `epsilon * dx / 8`, so kinetic runs become slow for small `epsilon` and fine grids. Long runs write a checkpoint to the result file every 10 minutes. See [Troubleshooting](../troubleshooting.md).

## Step 1: run the solvers

Start MATLAB in the `scr/` folder so that the relative output path `Data/` exists (see [Getting started](../getting-started/index.md)). Then run:

```matlab
example  = 1;
tau      = 1;
t_end    = 0.1;     % multiple of 1/nx_inner = 0.02
nx_inner = 50;
nv       = 500;
epsilon  = 0.1;

kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv);
global_netnondc_hf(example, tau, t_end, nx_inner, nv);
global_netnondc_m(example, tau, t_end, nx_inner, nv);
```

The values above are only an illustration; any values that satisfy the rules in the previous section work.

## Step 2: load the files

The file names are built from the arguments with MATLAB string concatenation. Build them the same way when loading, so that the numbers are formatted exactly as in the solvers:

```matlab
kin_file = "Data/non_kinex" + example + "t" + t_end + "eps" + epsilon + ...
           "tau" + tau + "nx" + nx_inner + "nv" + nv + ".mat";
hf_file  = "Data/min_non_hfex" + example + "t" + t_end + "tau" + tau + ...
           "nx" + nx_inner + "nv" + nv + "testB.mat";
m_file   = "Data/min_non_mex" + example + "t" + t_end + "tau" + tau + ...
           "nx" + nx_inner + "nv" + nv + ".mat";

kin = load(kin_file);
hf  = load(hf_file);
m   = load(m_file);
```

!!! tip "Checkpoint or final result?"
    A checkpoint of the kinetic solver is saved under the same name as the final result, and it additionally contains `time_kin`, the simulation time of the checkpoint. The final save does not contain `time_kin`. If `isfield(kin, "time_kin")` is true, the run did not finish and the file holds an intermediate state.

The full naming patterns are listed in [Output files](../reference/output-files.md).

## Step 3: compare on the inner cells

The first and last rows are ghost cells. In the kinetic solver they hold the boundary and node-coupling distributions; in the macroscopic solvers they hold the Dirichlet values at exterior ends and the Robin conditions at node ends. Compare on the inner cells, rows `2` to `nx_inner + 1`:

```matlab
inner = 2:nx_inner+1;

% Maximum difference per edge (one value per column)
drho_hf = max(abs(kin.rhoK(inner, :) - hf.rhoI(inner, :)), [], 1);
drho_m  = max(abs(kin.rhoK(inner, :) - m.rhoI(inner, :)),  [], 1);
dp_hf   = max(abs(kin.pK(inner, :)   - hf.pI(inner, :)),   [], 1);
dp_m    = max(abs(kin.pK(inner, :)   - m.pI(inner, :)),    [], 1);

disp(table((1:size(kin.rhoK, 2))', drho_hf', drho_m', dp_hf', dp_m', ...
     'VariableNames', {'edge', 'rho_hf', 'rho_m', 'p_hf', 'p_m'}))
```

## Step 4: plot the density per edge

The files do not store cell coordinates. For plotting, the example below places the inner cells at their centres `(k - 0.5) * dx`:

```matlab
nE = size(kin.rhoK, 2);
x  = ((1:nx_inner) - 0.5) / nx_inner;

figure
for iE = 1:nE
    subplot(1, nE, iE)
    plot(x, kin.rhoK(inner, iE), 'k-', ...
         x, hf.rhoI(inner, iE),  'b--', ...
         x, m.rhoI(inner, iE),   'r:')
    title("edge " + iE)
    xlabel('x')
end
legend('kinetic', 'half-moment (hf)', 'Maxwellian (m)')
```

For networks with many edges (example 4 has 10), use a layout with several rows instead of `subplot(1, nE, iE)`.

## Studying the limit epsilon → 0

The macroscopic file names do not depend on `epsilon`, so one macroscopic run serves as the limit for a series of kinetic runs:

```matlab
eps_list = [0.1 0.05 0.025];
err_hf   = zeros(size(eps_list));

for k = 1:numel(eps_list)
    kinetic_net_non(example, eps_list(k), tau, t_end, nx_inner, nv);
    kin_file = "Data/non_kinex" + example + "t" + t_end + "eps" + eps_list(k) + ...
               "tau" + tau + "nx" + nx_inner + "nv" + nv + ".mat";
    kin = load(kin_file);
    err_hf(k) = max(abs(kin.rhoK(inner, :) - hf.rhoI(inner, :)), [], 'all');
end
```

Every kinetic run writes its own file, because `epsilon` is part of the kinetic file name. Each halving of `epsilon` halves the kinetic time step, so the runs take longer as `epsilon` decreases.
