# global_netnondc_m

`global_netnondc_m` solves the diffusion limit of the kinetic model on a network with Maxwellian coupling conditions at the nodes. It uses the same discretisation and Schwarz iteration as [global_netnondc_hf](global-netnondc-hf.md). It differs in the coupling conditions, in the Robin constant, and in which half-range moments enter the coupling.

## Signature

```matlab
global_netnondc_m(example, tau, t_end, nx_inner, nv)
```

The function returns no output arguments. It writes the result to a `.mat` file in `Data/` (see [Output file](#output-file)).

## What it does

On every edge the solver advances the convection-diffusion equation for

$$
z = p - a^2 \rho, \qquad a = \sqrt{3}.
$$

The steps are:

1. It reads the network and boundary states from `setup_network_topology(example)`.
2. It builds linearised kinetic boundary distributions on a velocity grid on [-8, 8] with `nv` cells.
3. It computes the first and second half-range velocity moments of the distribution that enters each node.
4. It passes these moments to `couplingm`, which returns a constant pressure, velocity and density per edge.
5. It couples the edges at the nodes with optimised Robin transmission conditions and solves the edges with a Schwarz domain-decomposition iteration in each time step.
6. At the end it recovers the density as `rhoI = (pI - z) / a^2`.

The coupling is described in [Coupling conditions](../concepts/coupling-conditions.md). The time stepping, Robin parameters and Schwarz iteration are described in [Schwarz iteration and Robin parameters](../concepts/domain-decomposition.md).

## Arguments

All arguments must be scalar doubles.

| Argument | Meaning |
|---|---|
| `example` | ID of the network topology, see [Network examples](../reference/examples.md). Every node must have exactly three edges (examples 1 to 5); the solver stops with an error otherwise. |
| `tau` | Diffusion coefficient. |
| `t_end` | Final time. The solver takes `round(t_end/dt)` steps with `dt = dx`. |
| `nx_inner` | Number of inner grid cells per edge. Every edge is the interval [0, 1], so `dx = 1/nx_inner`. Each edge end also gets one ghost cell. |
| `nv` | Number of velocity cells on [-8, 8]. Optional, default `500`. The solver uses it only to compute the half-range moments and the initial density. |

!!! warning "Example 0"
    The header of `global_netnondc_m.m` states that example 0 (two edges) is not supported by this solver and has its own solver, `ex0_netnondc_hf`. Use `example` values 1 to 5. See [Running the solvers](index.md).

## Differences from global_netnondc_hf

The two macroscopic solvers share the grid, initial state, Robin parameter optimisation, system matrices and time loop. They differ in these points:

| | `global_netnondc_m` | `global_netnondc_hf` |
|---|---|---|
| Node coupling function | `couplingm.m` (Maxwellian node conditions) | `couplinghf.m` (half-moment approximation) |
| Half-range moments passed to the coupling | 1st and 2nd: `g = [u1; p1]` | 0th, 1st and 2nd: `g = [rho1; u1; p1]` |
| Robin constant `delta_2` | `3*sqrt(2*pi)/(2*(pi-2))` (about 3.2936) | `2.9155` |
| `del1` in the coupling (examples > 0) | `4/(3*sqrt(2*pi))` | `0.528767` |
| Size of the coupling system (examples > 0) | `3*nE` unknowns | `4*nE` unknowns |
| Output file | `Data/min_non_mex...nv<nv>.mat` | `Data/min_non_hfex...nv<nv>.mat` |

## Running it

Run MATLAB from the `src/` folder so that `Data/` resolves to `src/Data/`:

```matlab
cd src
global_netnondc_m(2, 1, 1, 100)
```

This solves example 2 with `tau = 1`, `t_end = 1`, `nx_inner = 100` and the default `nv = 500`.

### Console output

While it optimises the Robin parameters, the solver prints one line per sweep over the nodes. There are at most 20 sweeps, and the loop stops early when the largest change in alpha drops below `1e-6`:

```text
alpha sweep 1: max. nodal spectral radius ..., max. change in alpha ...
```

If the Schwarz iteration of a time step still changes `z` by more than `1e-8` after its last iteration (at most 100 iterations), MATLAB issues a warning:

```text
Schwarz iteration did not converge after <i> iterations (change <dz>).
```

See [Troubleshooting](../troubleshooting.md) for what to do in that case.

## Output file

The result is saved to

```text
Data/min_non_mex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat
```

The numbers are inserted as MATLAB converts them to strings. The run above writes `Data/min_non_mex2t1tau1nx100nv500.mat`.

The file contains the state at `t_end` only:

| Variable | Shape | Content |
|---|---|---|
| `rhoI` | `nx_inner+2` × `nE` | Density per cell and edge, including the ghost cells. |
| `uI` | `nx_inner+2` × `nE` | Velocity from `couplingm`, constant along each edge. |
| `pI` | `nx_inner+2` × `nE` | Pressure from `couplingm`, constant along each edge. |
| `z` | `nx_inner+2` × `nE` | `p - 3*rho` per cell and edge. |
| `rhoB`, `uB`, `pB` | 1 × `nE` | Boundary states from `setup_network_topology`. |
| `example`, `tau`, `t_end`, `nx_inner`, `nv` | scalars | The input arguments. |

Load and plot the density on each edge:

```matlab
S = load("Data/min_non_mex2t1tau1nx100nv500.mat");
plot(S.rhoI(2:end-1, :))   % inner cells only, one line per edge
```

The [Output files](../reference/output-files.md) page lists the files of all solvers.

!!! note
    `save` fails if the `Data/` folder does not exist relative to the current MATLAB folder.

## Dependencies

- `setup_network_topology.m`
- `couplingm.m`
- The local helper functions `node_spectral_radius` and `update_kappa` in the same file. See the [Function reference](../reference/functions.md).
- The MATLAB functions `fminsearch`, `decomposition` and `linsolve` (the last one is called in `couplingm`).
