# Reference overview

The reference pages list the exact function signatures, the built-in network examples and the files the solvers write. Use them to look up details after you have read the [concepts](../concepts/index.md) and [usage](../usage/index.md) pages.

## Pages

| Page | Contents |
| --- | --- |
| [Function reference](functions.md) | Signatures, argument validation, defaults and outputs of `kinetic_net_non`, `global_netnondc_hf`, `global_netnondc_m`, `couplinghf`, `couplingm` and `setup_network_topology`, plus the local helpers `node_spectral_radius` and `update_kappa`. Also lists the fixed internal constants. |
| [Network examples](network-examples.md) | Examples 0 to 5 from `setup_network_topology`: edges, nodes, connectivity, edge orientation, exterior edges and boundary values `pB`, `uB`, `rhoB`. |
| [Output files](output-files.md) | Naming patterns and contents of the `.mat` files written to `Data/`, including the kinetic checkpoint file, and the layout of the saved arrays. |

## Inputs and outputs at a glance

The code has no configuration layer:

- It reads no environment variables and no configuration files.
- All inputs are function arguments. The three solvers validate them in `arguments` blocks. The only default is `nv = 500`, the number of velocity cells.
- All other parameters are fixed in the source. Examples are the velocity range `[-8, 8]`, the sound speed `a = sqrt(3)` and the 600-second checkpoint interval. To change them, you edit the `.m` files.
- The network is selected by the `example` number. New networks are added as branches in `setup_network_topology.m`. See [Adding a network example](../usage/custom-networks.md).

The only files written are `.mat` files in `Data/`:

| Solver | File written |
| --- | --- |
| `kinetic_net_non` | `Data/non_kinex<...>.mat`. During the run, a checkpoint goes to `Data/tempnon_kinex<...>.mat` first and is then moved over the result file. |
| `global_netnondc_hf` | `Data/min_non_hfex<...>testB.mat` |
| `global_netnondc_m` | `Data/min_non_mex<...>.mat` |

`Data/` is a relative path, so MATLAB must run with `scr/` as its current folder. The repository already contains `scr/Data/`. See [Getting started](../getting-started/index.md).

The solvers also print messages to the MATLAB command window:

- the `alpha sweep` lines of the macroscopic solvers
- the checkpoint message of the kinetic solver
- a warning if the Schwarz iteration does not converge

See [Troubleshooting](../troubleshooting.md) for how to read these messages.
