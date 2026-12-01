# Getting started

This page lists what you need to run the network-incomp solvers and how to set up a working folder so that results are saved correctly. After that, continue with the [first run](first-run.md).

## Requirements

The repository consists of MATLAB function files in `scr/`. You need a MATLAB installation. There are no other dependencies, configuration files or environment variables.

The code uses the following MATLAB features. They show which MATLAB functionality your installation must provide:

| Feature | Used in | Purpose |
|---|---|---|
| `arguments` blocks (function argument validation) | all solvers, `couplinghf.m`, `couplingm.m` | Check the input arguments and set the default `nv = 500` |
| `decomposition` | `global_netnondc_hf.m`, `global_netnondc_m.m` | Factorize the edge system matrices once before the time loop |
| `fminsearch`, `optimset` | `global_netnondc_hf.m`, `global_netnondc_m.m` | Optimize the Robin parameters at the nodes |
| `linsolve` | `couplingm.m`, `couplinghf.m` (example 0) | Solve the linear system of the coupling conditions |
| `speye`, `spdiags`, `eig`, `nthroot` | solvers and coupling functions | Sparse matrices, spectral radius, constants |
| `save`, `movefile`, `tic`/`toc` | all solvers | Write results and periodic checkpoints |

!!! note
    `arguments` blocks are only available in MATLAB R2019b and later. Older releases cannot parse the solver files.

## Get the code

Clone the repository and change into the `scr/` folder:

```bash
git clone https://github.com/industrial-math/network-incomp
cd network-incomp/scr
```

The folder contains:

| File | Role |
|---|---|
| `kinetic_net_non.m` | Kinetic BGK reference solver |
| `global_netnondc_hf.m` | Diffusion-limit solver with half-moment coupling |
| `global_netnondc_m.m` | Diffusion-limit solver with Maxwellian coupling |
| `couplinghf.m`, `couplingm.m` | Macroscopic coupling conditions at the nodes |
| `setup_network_topology.m` | Network examples 0 to 5 |
| `Data/` | Output folder for the `.mat` result files |

## Work from the `scr/` folder

All three solvers write their results with a relative path that starts with `Data/`, for example:

```matlab
dataname = "Data/min_non_hfex" + example + "t" + t_end + ... + "testB.mat";
save(dataname, ...);
```

MATLAB resolves this path against the current folder, not against the location of the solver file. Make `scr/` the current folder before you call a solver. In MATLAB:

```matlab
cd path/to/network-incomp/scr
```

Adding `scr/` to the MATLAB path with `addpath` is not enough: the solvers would run, but `save` would fail at the end of the run unless a `Data/` folder also exists in the current folder.

!!! warning
    `kinetic_net_non` writes a checkpoint to `Data/` every 10 minutes of wall-clock time. If `Data/` cannot be found, the run fails at the first checkpoint or at the end, and the computation up to that point is lost.

## The `Data/` folder

The folder `scr/Data/` already exists in the repository. It contains only an empty placeholder file, `dummy`, so that Git keeps the folder. You do not need to create it.

To check that MATLAB sees the folder from your current location:

```matlab
exist('Data', 'dir')   % returns 7 if the folder exists
```

The solvers write the following files to it:

| Solver | File name pattern |
|---|---|
| `kinetic_net_non` | `Data/non_kinex<...>.mat` (checkpoints go through `Data/tempnon_kinex<...>.mat`) |
| `global_netnondc_hf` | `Data/min_non_hfex<...>testB.mat` |
| `global_netnondc_m` | `Data/min_non_mex<...>.mat` |

The full naming patterns and the saved variables are described in [Output files](../reference/output-files.md).

## Next steps

- [First run](first-run.md): run a macroscopic solver and the kinetic reference solver on a single junction.
- [Concepts](../concepts/index.md): the model and the numerical methods behind the solvers.
- [Running the solvers](../usage/index.md): which solver to use and with which arguments.
- [Troubleshooting](../troubleshooting.md): what to do if a run fails or does not converge.
