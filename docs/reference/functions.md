# Function reference

This page lists every MATLAB function in `scr/` with its signature, inputs and return values. It ends with a table of the fixed internal constants. There is no configuration file, so these constants can only be changed in the source.

## Overview

The repository contains seven function files. The two macroscopic solvers also contain two local helper functions each.

| Function | File | Called by |
|---|---|---|
| `setup_network_topology` | `scr/setup_network_topology.m` | all four solvers |
| `couplinghf` | `scr/couplinghf.m` | `global_netnondc_hf`, `kinetic_net_non`, `ex0_netnondc_hf` |
| `couplingm` | `scr/couplingm.m` | `global_netnondc_m` |
| `kinetic_net_non` | `scr/kinetic_net_non.m` | user |
| `global_netnondc_hf` | `scr/global_netnondc_hf.m` | user |
| `global_netnondc_m` | `scr/global_netnondc_m.m` | user |
| `ex0_netnondc_hf` | `scr/ex0_netnondc_hf.m` | user |
| `node_spectral_radius` | local function in `global_netnondc_hf.m` and `global_netnondc_m.m` | the enclosing solver |
| `update_kappa` | local function in `global_netnondc_hf.m` and `global_netnondc_m.m` | the enclosing solver |

```mermaid
graph TD
    K[kinetic_net_non] --> T[setup_network_topology]
    K --> HF[couplinghf]
    GHF[global_netnondc_hf] --> T
    GHF --> HF
    GHF --> NSR1[node_spectral_radius]
    GHF --> UK1[update_kappa]
    GM[global_netnondc_m] --> T
    GM --> M[couplingm]
    GM --> NSR2[node_spectral_radius]
    GM --> UK2[update_kappa]
    E0[ex0_netnondc_hf] --> T
    E0 --> HF
```

## Solvers

The four solvers return nothing. They write their results to a `.mat` file in `Data/`, relative to the current folder. See [Output files](output-files.md) for the file names and stored variables.

### kinetic_net_non

```matlab
kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)
```

This is the reference solver for the scaled kinetic BGK equation on a network. It applies kinetic coupling conditions at the nodes. See [kinetic_net_non](../usage/kinetic-net-non.md) and [Kinetic reference solver](../concepts/kinetic-solver.md).

| Argument | Validation | Meaning |
|---|---|---|
| `example` | `(1,1) double` | ID of the network topology, see [Network examples](examples.md) |
| `epsilon` | `(1,1) double` | scaling parameter (Knudsen number) |
| `tau` | `(1,1) double` | relaxation parameter |
| `t_end` | `(1,1) double` | final time |
| `nx_inner` | `(1,1) double` | number of inner grid cells per edge (edges are `[0,1]`) |
| `nv` | none, default `500` | number of velocity cells on `[-8, 8]` |

The output file is `Data/non_kinex<...>.mat`. It holds the moments `rhoK`, `uK`, `pK` and `TK`, each of size `nx_inner+2` × `nE`. The solver writes a checkpoint every 600 seconds of wall-clock time.

The solver calls `couplinghf` and uses only its first two outputs (pressure and velocity). They build the well-prepared initial distribution.

### global_netnondc_hf

```matlab
global_netnondc_hf(example, tau, t_end, nx_inner, nv)
```

This solver handles the convection-diffusion equation for `z = p - a^2*rho` on every edge. The coupling data comes from half-range moments through `couplinghf`. See [global_netnondc_hf](../usage/global-netnondc-hf.md).

| Argument | Validation | Meaning |
|---|---|---|
| `example` | `(1,1) double` | ID of the network topology; only `example > 0` is supported |
| `tau` | `(1,1) double` | diffusion coefficient |
| `t_end` | `(1,1) double` | final time |
| `nx_inner` | `(1,1) double` | number of inner grid cells per edge |
| `nv` | `(1,1) double`, default `500` | number of velocity cells on `[-8, 8]` |

The output file is `Data/min_non_hfex<...>testB.mat`. It stores `rhoI`, `uI`, `pI`, `z`, `rhoB`, `uB`, `pB` and the input parameters. The solver prints one `alpha sweep` line per optimisation sweep.

### global_netnondc_m

```matlab
global_netnondc_m(example, tau, t_end, nx_inner, nv)
```

This solver has the same structure as `global_netnondc_hf`. The difference is that it uses Maxwellian node conditions through `couplingm`, which needs only the first and second half-range moments. It also uses a different `delta_2`. See [global_netnondc_m](../usage/global-netnondc-m.md).

The arguments and their validation are the same as for `global_netnondc_hf`. The output file is `Data/min_non_mex<...>.mat` and holds the same variables.

### ex0_netnondc_hf

```matlab
ex0_netnondc_hf(tau, t_end, nx_inner, nv)
```

This solver handles the convection-diffusion equation for `z = p - a^2*rho` on the two edges of example 0. `example` is not an argument: it is fixed to 0 inside the function. The function asserts that the network has one node with two edges. The coupling data comes from half-range moments through `couplinghf`.

| Argument | Validation | Meaning |
|---|---|---|
| `tau` | `(1,1) double` | diffusion coefficient |
| `t_end` | `(1,1) double` | final time |
| `nx_inner` | `(1,1) double` | number of inner grid cells per edge |
| `nv` | `(1,1) double`, default `500` | number of velocity cells on `[-8, 8]` |

The output file is `Data/non_hfex0t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat`. It stores the same variables as `global_netnondc_hf`. The Robin parameters are set in closed form, so the solver uses no `fminsearch` and no local helpers. After the time loop it prints one line `Schwarz iterations per time step: min <min>, max <max>`.

## Network setup

### setup_network_topology

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(example)
```

This function returns the network description for a built-in example. The input is not validated by an `arguments` block. For any value other than 0 to 5 it raises the error `Unknown example. Choose 0, 1, 2, 3, 4 or 5.`

| Output | Meaning |
|---|---|
| `nE` | number of edges |
| `nN` | number of nodes |
| `N` | cell array with one struct per node, with the fields described below |
| `pB`, `uB`, `rhoB` | row vectors of length `nE` with pressure, velocity and density at the exterior edge ends |

Each node struct `N{iN}` has three fields:

`N{iN}.iE`
:   indices of the edges attached to node `iN`

`N{iN}.sign`
:   `+1` if the edge starts at the node (`x = 0`), `-1` if it ends there (`x = 1`)

`N{iN}.ad`
:   `0` for an exterior edge end, `> 0` for an inner edge (the index of the adjacent node)

See [Network topology](../concepts/network-topology.md) and [Network examples](examples.md).

## Coupling functions

Both coupling functions build and solve one global linear system for the coupled macroscopic state on all edges. See [Coupling conditions](../concepts/coupling-conditions.md).

### couplinghf

```matlab
[S, q, rho] = couplinghf(example, g, nE, nN, N)
```

This function computes the coupling conditions from the half-moment approximation and the kinetic coupling conditions.

| Argument | Validation | Meaning |
|---|---|---|
| `example` | `(1,1) double` | `0` selects the fixed two-edge system (used by `kinetic_net_non` and `ex0_netnondc_hf`); any other value selects the general network assembly |
| `g` | `(:,:) double` | half-range moments per edge; the solvers pass `[rho1; u1; p1]` (3 × `nE`) |
| `nE` | `(1,1) double` | number of edges |
| `nN` | `(1,1) double` | number of nodes |
| `N` | `cell` | node structs from `setup_network_topology` |

| Output | Meaning |
|---|---|
| `S` | row vector of length `nE`; the solvers use it as the pressure per edge |
| `q` | row vector of length `nE`; the solvers use it as the velocity per edge |
| `rho` | row vector of length `nE`; the coupled density per edge |

The system has `4*nE` unknowns. Only the first three blocks of `nE` entries are returned. For `example == 0` the function solves a fixed 8 × 8 system with `linsolve`. Otherwise it assembles `A` node by node and solves with `A \ b`.

### couplingm

```matlab
[S, q, rho] = couplingm(example, g, nE, nN, N)
```

This function computes the Maxwellian node coupling conditions. Its arguments and outputs have the same meaning and validation as in `couplinghf`. The one difference is the input `g`: `global_netnondc_m` passes `[u1; p1]` (2 × `nE`).

For `example == 0` the function runs the same fixed 8 × 8 system as `couplinghf`. Otherwise it assembles a system with `3*nE` unknowns and solves it with `linsolve`.

## Local helpers

`global_netnondc_hf.m` and `global_netnondc_m.m` define these two helpers. The definitions are identical in both files. As local functions, they can only be called from within their file.

### node_spectral_radius

```matlab
rho = node_spectral_radius(al, tau, dx, kappa, uI, iN, N, delta_2)
```

This helper returns the spectral radius of the Robin iteration at node `iN` for the parameter vector `al`. `al` holds one value per attached edge end. The solver uses this value as the objective for `fminsearch` when it optimises the Robin parameters.

| Argument | Meaning |
|---|---|
| `al` | Robin parameters for the edges attached to node `iN` |
| `tau` | diffusion coefficient |
| `dx` | grid spacing |
| `kappa` | transmission factors, `nE` × 2 (column 1: end `x = 0`, column 2: end `x = 1`) |
| `uI` | velocity field, `nx` × `nE` (first row used) |
| `iN` | node index |
| `N` | node structs |
| `delta_2` | constant of the Robin transmission conditions |

The output `rho` is the largest absolute eigenvalue of the nodal iteration matrix.

### update_kappa

```matlab
kappa = update_kappa(kappa, alpha_opt, iN, root, uI, tau, dx, nx, N, delta_2)
```

This helper updates the transmission factors of the inner edges of node `iN`. The update is at the other end of each edge and is determined by the Robin condition at node `iN`. Exterior edges (`ad == 0`) are left unchanged.

| Argument | Meaning |
|---|---|
| `kappa` | current transmission factors, `nE` × 2 |
| `alpha_opt` | Robin parameters, `nE` × `nN` |
| `iN` | node index |
| `root` | roots of the characteristic equation per edge, 2 × `nE` |
| `uI`, `tau`, `dx`, `nx`, `N`, `delta_2` | as above; `nx` is the number of cells including ghost cells |

The output `kappa` is the updated transmission factor array. See [Schwarz iteration and Robin parameters](../concepts/domain-decomposition.md) for how both helpers are used.

## Fixed internal constants

These values are set in the source code. Changing them means editing the `.m` files.

| Constant | Value | Where |
|---|---|---|
| Velocity range | `[-8, 8]`, cell midpoints, `dv = 16/nv` | all four solvers |
| Maxwellian | `M = exp(-v.^2/2)/sqrt(2*pi)` | all four solvers |
| Edge domain | `[0, 1]`, `dx = 1/nx_inner` | all four solvers |
| Ghost cells | one per edge end, `nx = nx_inner + 2` | all four solvers |
| Initial state | `rho = 1`, `u = 0`, `p = 1` on every edge | all four solvers |
| Sound speed `a` | `sqrt(3)` | `global_netnondc_hf`, `global_netnondc_m`, `ex0_netnondc_hf` |
| `delta_2` | `2.9155` | `global_netnondc_hf` |
| `delta_2` | `3*sqrt(2*pi)/(2*(pi-2))` | `global_netnondc_m` |
| `delta_2` | `sqrt(2*pi)/(2*(pi-2))` | `ex0_netnondc_hf` |
| Macroscopic time step | `dt = dx`, `round(t_end/dx)` steps | `global_netnondc_hf`, `global_netnondc_m`, `ex0_netnondc_hf` |
| Robin parameter start value | `1` | `global_netnondc_hf`, `global_netnondc_m` |
| `fminsearch` options | `TolX 1e-10`, `TolFun 1e-8`, `MaxFunEvals 5000`, `MaxIter 5000` | `global_netnondc_hf`, `global_netnondc_m` |
| Alpha sweeps | at most 20, stop when the max. change in alpha is `< 1e-6` | `global_netnondc_hf`, `global_netnondc_m` |
| Schwarz iteration | at most 100 iterations, stop when the change is `<= 1e-12 * max(1, max(abs(z)))` | `global_netnondc_hf`, `global_netnondc_m`, `ex0_netnondc_hf` |
| Schwarz warning threshold | change `> 1e-8` after the iteration | `global_netnondc_hf`, `global_netnondc_m`, `ex0_netnondc_hf` |
| Kinetic time step | `epsilon*dx/8`, capped at the remaining time | `kinetic_net_non` |
| Checkpoint interval | 600 s wall-clock time | `kinetic_net_non` |
| Kinetic node matrix `C3` | `ones(2) - eye(2)` for example 0, `(ones(3) - eye(3))/2` otherwise | `kinetic_net_non` |
| `del1` | `4/sqrt(2*pi)` (example 0), `0.528767` (otherwise) | `couplinghf` |
| `del1` | `4/sqrt(2*pi)` (example 0), `4/(3*sqrt(2*pi))` (otherwise) | `couplingm` |
| `alpha`, `beta`, `gamma`, `lambda` | boundary-layer constants, see [Coupling conditions](../concepts/coupling-conditions.md) | `couplinghf`, case 0 of `couplingm` |
