# Comparing kinetic and macroscopic results

This guide runs the kinetic reference solver for several decreasing values of `epsilon`, runs both macroscopic solvers with the same parameters, and compares the density on each edge. Use it to check how closely `global_netnondc_hf` and `global_netnondc_m` approximate the kinetic BGK model as `epsilon` goes to zero.

## What is compared

All three solvers save a density array with one row per grid cell and one column per edge:

| Solver | File | Density variable |
|---|---|---|
| `kinetic_net_non` | `Data/non_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat` | `rhoK` |
| `global_netnondc_hf` | `Data/min_non_hfex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>testB.mat` | `rhoI` |
| `global_netnondc_m` | `Data/min_non_mex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat` | `rhoI` |

Each array has `nx_inner + 2` rows. Row 1 and the last row are ghost cells at the edge ends. The inner cells are rows `2` to `nx_inner + 1`, and the comparison uses only these rows.

`rhoK` is the density moment of the perturbation `f` in `F = M + epsilon*f`. It is computed from the final distribution as `sum(f, 2) * dv` on each edge. `rhoI` is recovered from the macroscopic variable as `rhoI = (pI - z) / a^2` with `a = sqrt(3)`. See [Overview of the models](../concepts/index.md) for how the two models are related.

## Choose matching parameters

The file names contain the parameters, so the runs only line up if you use the same values everywhere:

| Parameter | Kinetic solver | Macroscopic solvers |
|---|---|---|
| `example` | Network topology | Same value. Must be 1 to 5, because the macroscopic solvers do not support example 0. |
| `tau` | Relaxation parameter | Diffusion coefficient. Use the same value. |
| `t_end` | Final time | Final time |
| `nx_inner` | Inner cells per edge | Inner cells per edge |
| `nv` | Velocity cells on [-8, 8] | Velocity cells used for the half-range moments of the boundary data. Defaults to 500 in all three solvers. |
| `epsilon` | Varied | Not used |

!!! note "Final time of the macroscopic solvers"
    The macroscopic solvers take `round(t_end/dx)` steps of size `dt = dx`, with `dx = 1/nx_inner`. If `t_end` is not a multiple of `dx`, they stop at `round(t_end/dx)*dx` instead of exactly `t_end`. The kinetic solver shortens its last step and stops exactly at `t_end`. Choose `t_end` as a multiple of `1/nx_inner` to avoid this difference.

## Run the solvers

Start MATLAB in `scr/`, because all solvers write to the relative path `Data/` (see [Installation and requirements](../getting-started/index.md)). The parameter values below are examples. Choose your own.

```matlab
example  = 1;      % one junction with three edges
tau      = 1;
t_end    = 0.5;    % a multiple of 1/nx_inner
nx_inner = 50;
nv       = 500;
epsilons = [0.1 0.05 0.025];

% Kinetic reference, one run per epsilon
for epsilon = epsilons
    kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv);
end

% Macroscopic limits (independent of epsilon, run once)
global_netnondc_hf(example, tau, t_end, nx_inner, nv);
global_netnondc_m(example, tau, t_end, nx_inner, nv);
```

!!! warning "Kinetic runs get slow quickly"
    The kinetic solver uses explicit upwind transport with the time step `dt = epsilon*dx/8`. The number of time steps grows like `1/epsilon`, and the relaxation term is scaled by `1/(epsilon^2*tau)`. Halving `epsilon` at least doubles the run time. Start with large values of `epsilon` and add smaller ones only when needed. For long runs, the solver writes a checkpoint to the output file every 10 minutes of wall-clock time. See [Troubleshooting](../troubleshooting.md).

## Build the file names

The solvers build their file names by concatenating MATLAB strings with numbers. Use the same expressions so that the number formatting matches:

```matlab
kinfile = @(epsilon) "Data/non_kinex" + example + "t" + t_end + "eps" + epsilon + ...
    "tau" + tau + "nx" + nx_inner + "nv" + nv + ".mat";
hffile  = "Data/min_non_hfex" + example + "t" + t_end + "tau" + tau + ...
    "nx" + nx_inner + "nv" + nv + "testB.mat";
mfile   = "Data/min_non_mex" + example + "t" + t_end + "tau" + tau + ...
    "nx" + nx_inner + "nv" + nv + ".mat";
```

## Load and compare the densities

The script below loads the two macroscopic results once. It then loads the kinetic result for each `epsilon` and computes the maximum absolute density difference on the inner cells of every edge.

```matlab
inner = 2:nx_inner+1;            % rows without the ghost cells

HF = load(hffile);
MX = load(mfile);
nE = size(HF.rhoI, 2);           % one column per edge

err_hf = zeros(numel(epsilons), nE);
err_m  = zeros(numel(epsilons), nE);

for k = 1:numel(epsilons)
    K = load(kinfile(epsilons(k)));
    if isfield(K, "time_kin")
        warning("%s is a checkpoint at time %g, not a final result.", ...
                kinfile(epsilons(k)), K.time_kin);
    end
    err_hf(k, :) = max(abs(K.rhoK(inner, :) - HF.rhoI(inner, :)), [], 1);
    err_m(k, :)  = max(abs(K.rhoK(inner, :) - MX.rhoI(inner, :)), [], 1);
end

disp(array2table([epsilons(:) err_hf], 'VariableNames', ...
    ["epsilon", "hf_edge" + (1:nE)]));
disp(array2table([epsilons(:) err_m], 'VariableNames', ...
    ["epsilon", "m_edge" + (1:nE)]));
```

??? note "Detecting checkpoint files"
    During a run, `kinetic_net_non` periodically overwrites its output file with a checkpoint that also contains `time_kin`, the simulation time of the checkpoint. The final save does not include `time_kin`. If a loaded kinetic file contains `time_kin`, the run was interrupted, and the data does not belong to `t_end`.

## Plot the results

Plot the density profiles per edge for all values of `epsilon` together with both macroscopic limits. The horizontal axis is the inner cell index (1 to `nx_inner`) on each edge. Edges are the interval [0, 1], and the orientation of each edge is defined by `N{iN}.sign` in [setup_network_topology](../reference/setup-network-topology.md).

```matlab
figure;
tiledlayout("flow");
for iE = 1:nE
    nexttile; hold on;
    for k = 1:numel(epsilons)
        K = load(kinfile(epsilons(k)));
        plot(1:nx_inner, K.rhoK(inner, iE), ...
             'DisplayName', "kinetic, \epsilon = " + epsilons(k));
    end
    plot(1:nx_inner, HF.rhoI(inner, iE), 'k--', 'DisplayName', 'global\_netnondc\_hf');
    plot(1:nx_inner, MX.rhoI(inner, iE), 'k:',  'DisplayName', 'global\_netnondc\_m');
    title("Edge " + iE); xlabel("inner cell"); ylabel("\rho");
    legend('Location', 'best');
end
```

To see how the difference changes as `epsilon` decreases, plot the errors from the previous section on logarithmic axes:

```matlab
figure;
loglog(epsilons, err_hf, '-o'); hold on;
loglog(epsilons, err_m,  '-s');
xlabel("\epsilon"); ylabel("max |rhoK - rhoI| on inner cells");
legend(["hf, edge " + (1:nE), "m, edge " + (1:nE)], 'Location', 'best');
```

## Other saved variables

The kinetic files also contain `uK`, `pK` and `TK`. The macroscopic files contain `uI`, `pI`, `z` and the boundary data `rhoB`, `uB` and `pB`. In the macroscopic solvers, `uI` and `pI` are constant on each edge, because they come from the coupling step. See [Output files](../reference/output-files.md) for the full list of variables in each file and their shapes.
