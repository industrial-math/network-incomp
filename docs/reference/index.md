# Function reference overview

The `scr/` folder contains six MATLAB functions: three solvers that you call directly, and three building blocks that the solvers call internally. This page lists them all and links to the detailed reference page for each.

## Functions in `scr/`

| Function | Signature | Purpose | Calls |
|---|---|---|---|
| [`kinetic_net_non`](kinetic-net-non.md) | `kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)` | Reference solver for the kinetic BGK model on a network, with kinetic coupling conditions at the nodes. Writes `Data/non_kinex<...>.mat`. | `setup_network_topology`, `couplinghf` |
| [`global_netnondc_hf`](global-netnondc-hf.md) | `global_netnondc_hf(example, tau, t_end, nx_inner, nv)` | Diffusion-limit solver for `z = p - a^2*rho` on every edge. Node coupling data comes from the 0th, 1st and 2nd half-range moments. Writes `Data/min_non_hfex<...>testB.mat`. | `setup_network_topology`, `couplinghf` |
| [`global_netnondc_m`](global-netnondc-m.md) | `global_netnondc_m(example, tau, t_end, nx_inner, nv)` | Diffusion-limit solver with Maxwellian node conditions. Node coupling data comes from the 1st and 2nd half-range moments. Writes `Data/min_non_mex<...>.mat`. | `setup_network_topology`, `couplingm` |
| [`couplinghf`](coupling-functions.md) | `[S, q, rho] = couplinghf(example, g, nE, nN, N)` | Solves the linear system of the half-moment coupling conditions at the nodes. Returns the pressure `S`, velocity `q` and density `rho` for each edge. | none |
| [`couplingm`](coupling-functions.md) | `[S, q, rho] = couplingm(example, g, nE, nN, N)` | Solves the linear system of the Maxwellian coupling conditions at the nodes. Returns `S`, `q` and `rho` for each edge. | none |
| [`setup_network_topology`](setup-network-topology.md) | `[nE, nN, N, pB, uB, rhoB] = setup_network_topology(example)` | Returns the network for a given example ID (0 to 5) and the macroscopic boundary values. | none |

In all three solvers, `nv` is optional and defaults to `500`.

!!! note "Supported examples"
    `setup_network_topology` accepts the example IDs 0, 1, 2, 3, 4 and 5. Any other ID raises an error. The headers of `global_netnondc_hf` and `global_netnondc_m` state that they support only `example > 0`, which are the networks whose junctions have three edges. Example 0 has its own solver.

The files `global_netnondc_hf.m` and `global_netnondc_m.m` also contain two local helper functions, `node_spectral_radius` and `update_kappa`. Both are used to optimize the Robin parameters. Because they are local functions, they can only be called from inside their file. See [Macroscopic limit and Schwarz iteration](../concepts/macroscopic-limit.md).

## How the functions depend on each other

```mermaid
graph LR
    K[kinetic_net_non] --> T[setup_network_topology]
    K --> HF[couplinghf]
    GHF[global_netnondc_hf] --> T
    GHF --> HF
    GM[global_netnondc_m] --> T
    GM --> CM[couplingm]
    K --> D1[(Data/non_kinex...mat)]
    GHF --> D2[(Data/min_non_hfex...testB.mat)]
    GM --> D3[(Data/min_non_mex...mat)]
```

## Call the solvers from `scr/`

The solvers save their results with relative paths that begin with `Data/`. The repository provides this folder as `scr/Data/`. For the paths to resolve, MATLAB's current folder must be `scr/` when you call a solver:

```matlab
cd path/to/network-incomp/scr
global_netnondc_hf(1, tau, t_end, nx_inner)
```

If you call a solver from any other folder, the `save` call at the end of the run fails, and so does the checkpointing in `kinetic_net_non`. The complete list of written files and their contents is on [Output files](output-files.md).
