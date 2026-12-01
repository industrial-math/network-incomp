# global_netnondc_m

`global_netnondc_m` solves the macroscopic diffusion limit of the kinetic model on a network, with Maxwellian coupling conditions at the nodes. It has the same structure as [global_netnondc_hf](global-netnondc-hf.md). This page describes the full interface and points out where the two solvers differ.

## Signature

```matlab
global_netnondc_m(example, tau, t_end, nx_inner, nv)
```

The function returns no output arguments. It writes its results to a `.mat` file in `Data/`. Call it with `scr/` as the working directory, because the output path is relative (see [Output file](#output-file)).

## What it does

On every edge, the solver computes the convection-diffusion equation for z = p - a²ρ. A Schwarz domain-decomposition iteration couples the edges at the nodes through optimized Robin transmission conditions. The difference from `global_netnondc_hf` is the coupling data at the nodes:

- `global_netnondc_m` uses only the first and second half-range velocity moments of the kinetic boundary distributions.
- It passes these moments to [`couplingm`](coupling-functions.md), the Maxwellian node conditions.

For the background, see [Macroscopic limit and Schwarz iteration](../concepts/macroscopic-limit.md) and [Junction coupling conditions](../concepts/coupling-conditions.md).

## Differences from global_netnondc_hf

| | `global_netnondc_hf` | `global_netnondc_m` |
|---|---|---|
| Coupling function | `couplinghf` | `couplingm` |
| Half-range moments used | 0th, 1st, 2nd | 1st, 2nd |
| Coupling data `g` | `[rho1; u1; p1]` (3 × nE) | `[u1; p1]` (2 × nE) |
| `delta_2` | `2.9155` | `3*sqrt(2*pi)/(2*(pi-2))` (about 3.2936) |
| Output file | `Data/min_non_hfex<...>testB.mat` | `Data/min_non_mex<...>.mat` |

Everything else is identical between the two solvers. This includes the discretization, the alpha optimization, the Schwarz iteration, the tolerances and the saved variables.

## Arguments

All arguments are validated as real scalars (`(1,1) double`). If you pass a non-scalar value, MATLAB raises an argument validation error.

`example`
:   ID of the network topology, passed to [`setup_network_topology`](setup-network-topology.md).
:   Only `example > 0` is supported. These are networks whose junctions have three edges.
:   The function header states that example 0 has its own solver.

`tau`
:   Diffusion coefficient.

`t_end`
:   Final time.

`nx_inner`
:   Number of inner grid cells per edge. Each edge is the interval [0, 1].

`nv`
:   Number of velocity cells on [-8, 8]. Default: `500`.
:   The velocity grid is only used to build the kinetic boundary distributions and their half-range moments.

## Fixed internal settings

These values are constants in the code. You cannot change them through arguments.

| Quantity | Value |
|---|---|
| `delta_2` (Robin constant) | `3*sqrt(2*pi)/(2*(pi-2))` |
| Sound speed `a` | `sqrt(3)` |
| Ghost cells per edge end | 1, so each edge has `nx = nx_inner + 2` cells |
| Grid spacing `dx` | `1/nx_inner` |
| Time step | `dt = dx` |
| Number of time steps | `round(t_end/dx)` |
| Velocity grid | cell midpoints on [-8, 8], `dv = 16/nv` |
| Initial state on all edges | ρ = 1, u = 0, p = 1 |
| Alpha start value | 1 for every (edge, node) pair |
| `fminsearch` options | `TolX 1e-10`, `TolFun 1e-8`, `MaxFunEvals 5000`, `MaxIter 5000` |
| Alpha sweeps | at most 20; stop when the largest change in alpha is below `1e-6` |
| Schwarz iterations per time step | at most 100; stop when the change is at most `1e-12 * max(1, max(abs(z)))` |
| Non-convergence warning threshold | final change `> 1e-8` |

The coupling step gives each edge a constant pressure and velocity:

- `pI` and `uI` are the coupled values from `couplingm`, repeated over all cells of the edge.
- At exterior edge ends, z is fixed to the Dirichlet value `pI - a^2 * rho_coup`.

## Console output

The solver prints one line per Gauss-Seidel sweep of the Robin parameter optimization:

```text
alpha sweep 1: max. nodal spectral radius ..., max. change in alpha ...
```

If the Schwarz iteration in a time step ends with a change above `1e-8`, MATLAB issues this warning:

```text
Schwarz iteration did not converge after <i> iterations (change <dz>).
```

See [Troubleshooting](../troubleshooting.md) for what to do about this warning.

## Output file

The results are saved to this path, relative to the working directory:

```text
Data/min_non_mex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat
```

For example, `global_netnondc_m(1, 1, 0.5, 100)` writes `Data/min_non_mex1t0.5tau1nx100nv500.mat`.

If a file with the same parameters already exists, it is overwritten.

| Variable | Shape | Content |
|---|---|---|
| `example`, `tau`, `t_end`, `nx_inner`, `nv` | scalar | The call arguments |
| `rhoI` | `nx_inner+2` × nE | Density at the final time, recovered as `(pI - z)/a^2` |
| `uI` | `nx_inner+2` × nE | Coupled velocity, constant along each edge |
| `pI` | `nx_inner+2` × nE | Coupled pressure, constant along each edge |
| `z` | `nx_inner+2` × nE | z = p - a²ρ at the final time |
| `rhoB`, `uB`, `pB` | 1 × nE | Boundary data from `setup_network_topology` |

In the arrays with `nx_inner+2` rows, the first and last rows are the ghost cells. See [Output files](output-files.md) for all files the code writes.

## Dependencies

- [`setup_network_topology.m`](setup-network-topology.md)
- [`couplingm.m`](coupling-functions.md)
