# Running the solvers

The repository has three solver entry points in `scr/`: a kinetic reference solver and two solvers for the macroscopic diffusion limit. This page explains when to use each one, which arguments they take and which network examples they accept.

## Which solver to use

`kinetic_net_non`
:   Solves the scaled kinetic BGK equation for the perturbation `f` of `F = M + epsilon*f` on every edge, with kinetic coupling conditions at the nodes. It produces reference values for the diffusion-limit solvers. The implementation is deliberately simple: explicit first-order upwind transport with a time step proportional to `epsilon*dx` on the full velocity grid. It is accurate but slow for small `epsilon`. See [Kinetic BGK model and node coupling](../concepts/kinetic-model.md).

`global_netnondc_hf`
:   Solves the convection-diffusion equation for `z = p - a^2*rho` on every edge. The edges are coupled by optimized Robin transmission conditions and solved with a Schwarz domain-decomposition iteration. The coupling data at the nodes comes from the 0th, 1st and 2nd half-range velocity moments of the kinetic boundary distributions, processed by `couplinghf` (half-moment coupling).

`global_netnondc_m`
:   Solves the same diffusion-limit problem as `global_netnondc_hf`, but with Maxwellian node conditions. The coupling data comes from the 1st and 2nd half-range moments only, processed by `couplingm`. The constant `delta_2` in the Robin conditions also differs from the half-moment solver.

The two macroscopic solvers are described in [Macroscopic coupling conditions](../concepts/coupling-conditions.md) and [Diffusion-limit solver and Schwarz iteration](../concepts/diffusion-limit-solver.md).

A typical workflow is to run one or both macroscopic solvers and compare them with a kinetic run that uses the same network and grid. See [Comparing kinetic and macroscopic results](comparing-results.md).

## Entry points and arguments

| Function | Arguments | Coupling at nodes | Supported `example` | Result file |
|---|---|---|---|---|
| `kinetic_net_non` | `example, epsilon, tau, t_end, nx_inner, nv` | kinetic transmission matrix `C3` | 0 to 5 | `Data/non_kinex<...>.mat` |
| `global_netnondc_hf` | `example, tau, t_end, nx_inner, nv` | `couplinghf` (half-moment) | 1 to 5 | `Data/min_non_hfex<...>testB.mat` |
| `global_netnondc_m` | `example, tau, t_end, nx_inner, nv` | `couplingm` (Maxwellian) | 1 to 5 | `Data/min_non_mex<...>.mat` |

The arguments mean the following:

| Argument | Meaning |
|---|---|
| `example` | ID of the network topology, defined in `setup_network_topology` (see [Network examples](../reference/network-examples.md)) |
| `epsilon` | Scaling parameter (Knudsen number); kinetic solver only |
| `tau` | Relaxation parameter in the kinetic solver, diffusion coefficient in the macroscopic solvers |
| `t_end` | Final time |
| `nx_inner` | Number of inner grid cells per edge; every edge is the interval [0, 1] |
| `nv` | Number of velocity cells on [-8, 8]; optional, default `500` |

The solvers have no return values. All results are written to `.mat` files in `Data/`, relative to the current folder. Run MATLAB from `scr/` so that this path resolves to `scr/Data/`. The file names and their contents are listed in [Output files](../reference/output-files.md).

!!! warning "Macroscopic solvers and example 0"
    `global_netnondc_hf` and `global_netnondc_m` support only `example > 0`. These are networks whose junctions have three edges. According to the header comments, example 0 (two edges at one node) has its own solver, and that solver is not one of the files in `scr/`. `kinetic_net_non` accepts example 0. For it, the node transmission matrix connects the two edges with full transmission.

## Example calls

From the `scr/` folder in MATLAB, with values chosen only for illustration:

```matlab
% Macroscopic diffusion limit, half-moment coupling, example 1
global_netnondc_hf(1, 1, 0.5, 100)

% Same problem with Maxwellian coupling
global_netnondc_m(1, 1, 0.5, 100)

% Kinetic reference with epsilon = 0.01, same tau, t_end and grid
kinetic_net_non(1, 0.01, 1, 0.5, 100)
```

When `nv` is omitted, all three use `nv = 500`. Pass it as the last argument to change it, for example `global_netnondc_hf(1, 1, 0.5, 100, 1000)`. The value of `nv` is also part of the output file name. To compare runs, use the same `nv` in each of them.

## What happens during a run

`global_netnondc_hf` and `global_netnondc_m`:

- Use the time step `dt = dx = 1/nx_inner` and take `round(t_end/dx)` steps.
- First optimize the Robin parameters node by node, in up to 20 sweeps. Each sweep prints a line like:

  ```text
  alpha sweep 1: max. nodal spectral radius ..., max. change in alpha ...
  ```

- Issue a warning if the Schwarz iteration in a time step has not converged after its iteration limit (100 iterations).

`kinetic_net_non`:

- Uses `dt = epsilon*dx/8`, so the run time grows as `epsilon` gets smaller.
- Writes a checkpoint to its result file every 600 seconds of wall-clock time. The checkpoint is first saved to a temporary file `Data/tempnon_kinex<...>.mat` and then moved over the result file. Each checkpoint prints `Saving checkpoint at simulation time: ...`.

The [first-run walkthrough](../getting-started/first-run.md) shows a complete run. [Troubleshooting](../troubleshooting.md) covers the warnings and errors. To run the solvers on your own network, see [Adding a network example](custom-networks.md).
