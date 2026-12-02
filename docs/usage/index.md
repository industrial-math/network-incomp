# Running the solvers

The repository has four solver functions in `scr/`: one kinetic reference solver and three solvers for the macroscopic diffusion limit. This page helps you choose between them and compares their inputs and output files.

## The four solvers

`kinetic_net_non`
:   Solves the scaled kinetic BGK equation for the perturbation `f` of `F = M + epsilon*f` on every edge, with kinetic coupling conditions at the nodes. Its header describes it as the reference for the diffusion-limit solvers. It is deliberately naive, using explicit upwind transport with a time step proportional to `epsilon*dx`, so it is slow for small `epsilon`. See [kinetic_net_non](kinetic-net-non.md) and [Kinetic reference solver](../concepts/kinetic-solver.md).

`global_netnondc_hf`
:   Solves the convection-diffusion equation for `z = p - a^2*rho` on every edge. The coupling data at the nodes comes from the 0th, 1st and 2nd half-range velocity moments of the kinetic boundary distributions (half-moment approximation, `couplinghf.m`). See [global_netnondc_hf](global-netnondc-hf.md).

`global_netnondc_m`
:   Solves the same diffusion-limit equation with Maxwellian node conditions. The coupling data comes from the 1st and 2nd half-range moments only (`couplingm.m`). See [global_netnondc_m](global-netnondc-m.md).

`ex0_netnondc_hf`
:   Solves the diffusion limit for `z = p - a^2*rho` on the two edges of example 0 (one node, full transmission). The edges are coupled at the node by Robin transmission conditions and solved with a Schwarz iteration. The coupling data comes from `couplinghf` (case 0).

Both macroscopic solvers couple the edges at the nodes through optimized Robin transmission conditions and use a Schwarz domain-decomposition iteration. They differ in the coupling function and in the constant `delta_2` of the Robin conditions. [Coupling conditions](../concepts/coupling-conditions.md) and [Schwarz iteration and Robin parameters](../concepts/domain-decomposition.md) explain both.

```mermaid
flowchart LR
    T[setup_network_topology] --> K[kinetic_net_non]
    T --> H[global_netnondc_hf]
    T --> M[global_netnondc_m]
    T --> E0[ex0_netnondc_hf]
    CH[couplinghf] --> K
    CH --> H
    CH --> E0
    CM[couplingm] --> M
    K -. reference for .-> H
    K -. reference for .-> M
```

`kinetic_net_non` also calls `couplinghf` to build a well-prepared initial distribution.

## Which solver to use

- Use `kinetic_net_non` to compute reference values for the kinetic model at a given `epsilon`.
- Use `global_netnondc_hf` for the macroscopic limit with half-moment coupling conditions.
- Use `global_netnondc_m` for the macroscopic limit with Maxwellian coupling conditions.
- Use `ex0_netnondc_hf` for the macroscopic limit on the two-edge network of example 0.

To compare the models, run them on the same network with the same `example`, `tau`, `t_end`, `nx_inner` and `nv`. The macroscopic solvers have no `epsilon` argument. [First run](../getting-started/first-run.md) walks through such a comparison.

!!! warning "Macroscopic solvers: only `example > 0`"
    The headers of `global_netnondc_hf` and `global_netnondc_m` state that only `example > 0` is supported, which are the networks with junctions of three edges. Example 0, which has two edges, is not supported by these solvers, and the functions do not check this. use `kinetic_net_non` or `ex0_netnondc_hf` for example 0. See [Network examples](../reference/examples.md).

## Comparison of inputs and outputs

| | `kinetic_net_non` | `global_netnondc_hf` | `global_netnondc_m` | `ex0_netnondc_hf` |
|---|---|---|---|---|
| Signature | `(example, epsilon, tau, t_end, nx_inner, nv)` | `(example, tau, t_end, nx_inner, nv)` | `(example, tau, t_end, nx_inner, nv)` | `(tau, t_end, nx_inner, nv)` |
| `epsilon` | scaling parameter (Knudsen number) | — | — | — |
| `tau` (header wording) | relaxation parameter | diffusion coefficient | diffusion coefficient | diffusion coefficient |
| `nv` default | 500 | 500 | 500 | 500 |
| Supported `example` | 0–5 | 1–5 | 1–5 | 0 only (no `example` argument, fixed to 0) |
| Node coupling | kinetic transmission matrix `C3` | `couplinghf` (0th, 1st, 2nd moments) | `couplingm` (1st, 2nd moments) | `couplinghf` (case 0) |
| Time step | `epsilon*dx/8` | `dx` | `dx` | `dx` |
| Output file | `Data/non_kinex<example>t<t_end>eps<epsilon>tau<tau>nx<nx_inner>nv<nv>.mat` | `Data/min_non_hfex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>testB.mat` | `Data/min_non_mex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat` | `Data/non_hfex0t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat` |
| Stored results | `rhoK`, `uK`, `pK`, `TK` | `rhoI`, `uI`, `pI`, `z`, `rhoB`, `uB`, `pB` | `rhoI`, `uI`, `pI`, `z`, `rhoB`, `uB`, `pB` | `rhoI`, `uI`, `pI`, `z`, `rhoB`, `uB`, `pB` |

For all three solvers:

- `example` selects a network from `setup_network_topology`.
- `t_end` is the final time.
- `nx_inner` is the number of inner grid cells per edge. Every edge is the interval `[0,1]`.
- `nv` is the number of velocity cells on `[-8, 8]`.

Each output file also stores the input parameters. [Output files](../reference/output-files.md) lists the array shapes.

## Calling a solver

The output paths are relative (`Data/...`), so run the solvers from the `scr/` folder. See [Getting started](../getting-started/index.md).

```matlab
cd scr
kinetic_net_non(1, epsilon, tau, t_end, nx_inner)      % kinetic reference
global_netnondc_hf(1, tau, t_end, nx_inner)            % half-moment coupling
global_netnondc_m(1, tau, t_end, nx_inner)             % Maxwellian coupling
ex0_netnondc_hf(tau, t_end, nx_inner)                  % example 0, half-moment coupling
```

Replace `epsilon`, `tau`, `t_end` and `nx_inner` with numbers. They become part of the output file name.

Console output while a solver runs:

- The macroscopic solvers print one `alpha sweep` line per optimisation sweep of the Robin parameters.
- `kinetic_net_non` prints a message each time it writes a checkpoint, which happens every 600 seconds of wall-clock time.
- `ex0_netnondc_hf` prints `Schwarz iterations per time step: min <i>, max <i>` at the end of the run.

For warnings and errors, see [Troubleshooting](../troubleshooting.md).
