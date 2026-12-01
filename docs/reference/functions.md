# Function reference

This page lists every MATLAB function in `scr/`: signatures, argument validation, defaults, outputs and the fixed constants used inside them. For the background, see the [concepts](../concepts/index.md) pages. For the saved files, see [output files](output-files.md).

## Overview

| Function | File | Role | Returns |
|---|---|---|---|
| `kinetic_net_non` | `scr/kinetic_net_non.m` | Kinetic BGK reference solver | nothing (writes a `.mat` file) |
| `global_netnondc_hf` | `scr/global_netnondc_hf.m` | Diffusion-limit solver with half-moment coupling | nothing (writes a `.mat` file) |
| `global_netnondc_m` | `scr/global_netnondc_m.m` | Diffusion-limit solver with Maxwellian coupling | nothing (writes a `.mat` file) |
| `couplinghf` | `scr/couplinghf.m` | Macroscopic coupling conditions, half-moment variant | `[S, q, rho]` |
| `couplingm` | `scr/couplingm.m` | Macroscopic coupling conditions, Maxwellian variant | `[S, q, rho]` |
| `setup_network_topology` | `scr/setup_network_topology.m` | Network description and boundary states | `[nE, nN, N, pB, uB, rhoB]` |
| `node_spectral_radius` | local in both `global_netnondc_*.m` | Objective for the Robin parameter optimization | `rho` |
| `update_kappa` | local in both `global_netnondc_*.m` | Updates transmission factors at inner edges | `kappa` |

The functions call each other as follows:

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
```

All three solvers write to the relative path `Data/`, so run them from the `scr/` folder. See [getting started](../getting-started/index.md).

## kinetic_net_non

```matlab
kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)
```

This function solves the scaled kinetic BGK equation for the perturbation `f` of `F = M + epsilon*f` on every edge, with kinetic coupling at the nodes. It is the reference for the diffusion-limit solvers. The header comment states that the solver is deliberately naive and therefore slow for small `epsilon`. See [Kinetic BGK model and node coupling](../concepts/kinetic-model.md).

| Argument | Validation | Default | Meaning |
|---|---|---|---|
| `example` | `(1,1) double` | required | Network ID, see [network examples](network-examples.md) |
| `epsilon` | `(1,1) double` | required | Scaling parameter (Knudsen number) |
| `tau` | `(1,1) double` | required | Relaxation parameter |
| `t_end` | `(1,1) double` | required | Final time |
| `nx_inner` | `(1,1) double` | required | Number of inner grid cells per edge |
| `nv` | none | `500` | Number of velocity cells on `[-8, 8]` |

**Output.** The function has no return values. It saves the following file:

```text
Data/non_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat
```

The file contains `example`, `epsilon`, `tau`, `t_end`, `nx_inner`, `nv`, `rhoK`, `uK`, `pK` and `TK`. The moment arrays have size `(nx_inner+2) x nE`.

**Checkpoints.** Every 600 seconds of wall-clock time, the function does the following:

1. It prints `Saving checkpoint at simulation time: ...`.
2. It writes `Data/tempnon_kinex<...>.mat`. This file also contains `time_kin`.
3. It moves that file over the result file.

**Dependencies.** The function calls `setup_network_topology` and `couplinghf`. It uses only the pressure and velocity returned by `couplinghf`, to build the well-prepared initial condition.

## global_netnondc_hf

```matlab
global_netnondc_hf(example, tau, t_end, nx_inner, nv)
```

This function solves the convection-diffusion equation for `z = p - a^2*rho` on every edge. The edges are coupled at the nodes by optimized Robin transmission conditions and solved with a Schwarz iteration. The coupling data comes from the 0th, 1st and 2nd half-range moments through `couplinghf`. See [Diffusion-limit solver and Schwarz iteration](../concepts/diffusion-limit-solver.md).

| Argument | Validation | Default | Meaning |
|---|---|---|---|
| `example` | `(1,1) double` | required | Network ID. The header comment states that only `example > 0` is supported. |
| `tau` | `(1,1) double` | required | Diffusion coefficient |
| `t_end` | `(1,1) double` | required | Final time |
| `nx_inner` | `(1,1) double` | required | Number of inner grid cells per edge |
| `nv` | `(1,1) double` | `500` | Number of velocity cells on `[-8, 8]` |

**Output.** The function has no return values. It saves the following file:

```text
Data/min_non_hfex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>testB.mat
```

The file contains `example`, `tau`, `t_end`, `nx_inner`, `nv`, `rhoI`, `uI`, `pI`, `z`, `rhoB`, `uB` and `pB`.

**Console output.**

- After each sweep of the Robin parameter optimization, the function prints `alpha sweep <k>: max. nodal spectral radius ..., max. change in alpha ...`.
- If the Schwarz iteration in a time step ends with a change above `1e-8`, it issues the warning `Schwarz iteration did not converge after <i> iterations (change ...)`.

**Dependencies.** The function calls `setup_network_topology`, `couplinghf` and the local helpers `node_spectral_radius` and `update_kappa`.

## global_netnondc_m

```matlab
global_netnondc_m(example, tau, t_end, nx_inner, nv)
```

This solver works like `global_netnondc_hf`, with two differences. It uses Maxwellian node conditions, so it passes only the 1st and 2nd half-range moments to `couplingm`. It also uses a different `delta_2` constant (see [fixed constants](#fixed-constants)).

The arguments, validation and default (`nv = 500`) are the same as for `global_netnondc_hf`. The header comment also states that only `example > 0` is supported.

**Output.** The function has no return values. It saves the following file:

```text
Data/min_non_mex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat
```

The file contains the same variables as the `global_netnondc_hf` result. The console output is the same as well.

**Dependencies.** The function calls `setup_network_topology`, `couplingm` and its own local copies of `node_spectral_radius` and `update_kappa`.

## couplinghf

```matlab
[S, q, rho] = couplinghf(example, g, nE, nN, N)
```

This function builds and solves a linear system from the half-moment approximation and the kinetic coupling conditions. The result is a coupled state per edge. See [Macroscopic coupling conditions](../concepts/coupling-conditions.md).

| Argument | Validation | Meaning |
|---|---|---|
| `example` | `(1,1) double` | Network ID. `0` selects a fixed two-edge system. |
| `g` | `(:,:) double` | Half-range moments per edge. The callers pass `[rho1; u1; p1]` (3 rows, `nE` columns). |
| `nE` | `(1,1) double` | Number of edges |
| `nN` | `(1,1) double` | Number of nodes |
| `N` | `cell` | Node description from `setup_network_topology` |

| Output | Size | Meaning (as used by the callers) |
|---|---|---|
| `S` | `1 x nE` | Coupled pressure per edge |
| `q` | `1 x nE` | Coupled velocity per edge |
| `rho` | `1 x nE` | Coupled density per edge |

How the system is solved depends on `example`:

- **`example == 0`**: a fixed 8 x 8 system, solved with `linsolve`. Here `del1 = 4/sqrt(2*pi)`.
- **Other examples**: a system of size `4*nE`, solved with `A \ b`. Here `del1 = 0.528767`.

Both branches use the constants `alpha`, `beta`, `gamma` and `lambda` defined in the file. The function returns only the first `3*nE` unknowns.

## couplingm

```matlab
[S, q, rho] = couplingm(example, g, nE, nN, N)
```

This is the Maxwellian variant of `couplinghf`. Its argument validation and outputs are the same.

- **Input `g`.** For `example > 0`, `g` holds the 1st and 2nd half-range moments, `[u1; p1]` (2 rows, `nE` columns), as passed by `global_netnondc_m`.
- **`example == 0`.** This branch is identical to the one in `couplinghf`: the same fixed 8 x 8 system with `del1 = 4/sqrt(2*pi)`. It assigns three entries per edge from `g`, so it expects `g` with three rows.
- **Other examples.** The system has size `3*nE` and uses `del1 = 4/(3*sqrt(2*pi))`. It is solved with `linsolve`.

## setup_network_topology

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(example)
```

This function returns the network description and the macroscopic boundary states for one of the predefined examples. It has no `arguments` block.

| Output | Meaning |
|---|---|
| `nE` | Number of edges |
| `nN` | Number of nodes |
| `N` | Cell array with one struct per node. `N{iN}.iE` lists the attached edges. `N{iN}.sign` is `+1` if the edge starts at the node (`x = 0`) and `-1` if it ends there (`x = 1`). `N{iN}.ad` is `0` for exterior edges and otherwise the index of the adjacent node. |
| `pB`, `uB`, `rhoB` | Boundary pressure, velocity and density, one entry per edge (`1 x nE`) |

The valid values of `example` are `0` to `5`. Any other value raises the error `Unknown example. Choose 0, 1, 2, 3, 4 or 5.`. The individual networks are listed in [network examples](network-examples.md). See also [Network representation](../concepts/network-topology.md).

## Local helper functions

The following two functions are defined at the end of both `global_netnondc_hf.m` and `global_netnondc_m.m`, and the two copies are identical. They are local functions, so you cannot call them from outside these files.

### node_spectral_radius

```matlab
rho = node_spectral_radius(al, tau, dx, kappa, uI, iN, N, delta_2)
```

This function computes the spectral radius of the Robin iteration at node `iN`. The argument `al` holds the Robin parameters, one per attached edge end. The function builds an `n x n` iteration matrix, where `n` is the number of edges at the node, and returns `max(abs(eig(Mi)))`. The solvers minimize this value with `fminsearch`.

### update_kappa

```matlab
kappa = update_kappa(kappa, alpha_opt, iN, root, uI, tau, dx, nx, N, delta_2)
```

For each inner edge (`ad > 0`) of node `iN`, this function updates the transmission factor at the edge's other end. That factor is determined by the Robin condition at `iN`. In `kappa`, column 1 is the end `x = 0` and column 2 is the end `x = 1`.

## Fixed constants

The following values are set in the code and are not function arguments.

| Constant | Value | Used in |
|---|---|---|
| Sound speed `a` | `sqrt(3)` | `global_netnondc_hf`, `global_netnondc_m` |
| `delta_2` (Robin conditions) | `2.9155` | `global_netnondc_hf` |
| `delta_2` (Robin conditions) | `(3*sqrt(2*pi))/(2*(pi-2))` | `global_netnondc_m` |
| Velocity range | `[-8, 8]`, `nv` cell-centred points, `dv = 16/nv` | all three solvers |
| Edge domain | `[0, 1]`, `dx = 1/nx_inner` | all three solvers |
| Ghost cells | one per edge end, `nx = nx_inner + 2` | all three solvers |
| Initial state | `rho0 = 1`, `u0 = 0`, `p0 = 1` on every edge | all three solvers |
| Macroscopic time step | `dt = dx` | `global_netnondc_hf`, `global_netnondc_m` |
| Schwarz iteration | at most 100 iterations, stop when change `<= 1e-12 * max(1, max(abs(z)))` | `global_netnondc_hf`, `global_netnondc_m` |
| Non-convergence warning | final change `> 1e-8` | `global_netnondc_hf`, `global_netnondc_m` |
| Robin parameter optimization | start value 1, at most 20 sweeps, stop when change in alpha `< 1e-6` | `global_netnondc_hf`, `global_netnondc_m` |
| `fminsearch` options | `TolX 1e-10`, `TolFun 1e-8`, `MaxFunEvals 5000`, `MaxIter 5000` | `global_netnondc_hf`, `global_netnondc_m` |
| Kinetic time step | `epsilon * dx / 8` (CFL), last step shortened to reach `t_end` | `kinetic_net_non` |
| Checkpoint interval | 600 s wall-clock time | `kinetic_net_non` |
| `del1` | `0.528767` (`example > 0`), `4/sqrt(2*pi)` (`example == 0`) | `couplinghf` |
| `del1` | `4/(3*sqrt(2*pi))` (`example > 0`), `4/sqrt(2*pi)` (`example == 0`) | `couplingm` |

!!! note
    The code reads no configuration files or environment variables. To change any of these constants, edit the corresponding `.m` file.
