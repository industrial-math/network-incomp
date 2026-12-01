# First run

This walkthrough runs the macroscopic diffusion-limit solver and the kinetic reference solver on example 1, a single junction of three edges, and shows how to load the saved results in MATLAB.

## Before you start

Start MATLAB in the `scr/` folder of the repository, or change to it with `cd`. All solvers write their results to the relative path `Data/`, and `scr/Data/` is the folder that already exists in the repository. See [Getting started](index.md) for the setup.

```matlab
cd path/to/network-incomp/scr
```

## The network: example 1

Example 1 is defined in `setup_network_topology.m`:

- three edges (`nE = 3`) and one node (`nN = 1`),
- all three edges start at the node (`N{1}.sign = [1 1 1]`), so the node sits at `x = 0` of every edge,
- all three edges are exterior edges (`N{1}.ad = [0 0 0]`), so each has a boundary state at its free end `x = 1`,
- boundary states `pB = [1 1 2]`, `uB = [0 0 0]`, `rhoB = [1 1 1]`.

Every edge is the interval [0, 1]. The pressure on edge 3 is higher than on edges 1 and 2, which drives the solution. See [Network examples](../reference/network-examples.md) for all predefined networks.

## Step 1: Run a macroscopic solver

The macroscopic solver `global_netnondc_hf` solves the convection-diffusion equation for `z = p - a^2*rho` on every edge, coupled at the node by half-moment coupling conditions. Its signature is:

```matlab
global_netnondc_hf(example, tau, t_end, nx_inner, nv)
```

| Argument | Meaning |
|---|---|
| `example` | ID of the network topology. Must be greater than 0 for this solver. |
| `tau` | Diffusion coefficient |
| `t_end` | Final time |
| `nx_inner` | Number of inner grid cells per edge |
| `nv` | Number of velocity cells on [-8, 8], optional, default 500 |

Run it on example 1 with 100 cells per edge up to time 0.1:

```matlab
global_netnondc_hf(1, 1, 0.1, 100)
```

The time step equals the cell width, `dt = dx = 1/nx_inner`, so this run takes `round(0.1/0.01) = 10` time steps.

### The "alpha sweep" lines

Before time stepping, the solver optimizes the parameters of the Robin transmission conditions at the nodes. It prints one line per sweep over the nodes:

```text
alpha sweep 1: max. nodal spectral radius ..., max. change in alpha ...
```

- **max. nodal spectral radius** is the largest spectral radius of the Robin (Schwarz) iteration over all nodes after this sweep, as minimized by `fminsearch`. Smaller values mean faster convergence of the Schwarz iteration at the nodes.
- **max. change in alpha** is the largest change of any Robin parameter compared with the previous sweep.

The sweeps stop when the change in alpha drops below `1e-6`, or after 20 sweeps. In example 1 all edges are exterior edges, so the transmission factors do not depend on the Robin parameters at another node and there is nothing to propagate between nodes.

If the Schwarz iteration in a time step does not converge within 100 iterations, MATLAB prints a warning of the form `Schwarz iteration did not converge after ... iterations (change ...)`. See [Troubleshooting](../troubleshooting.md).

The details of the method are described in [Diffusion-limit solver and Schwarz iteration](../concepts/diffusion-limit-solver.md).

### The Maxwellian variant

`global_netnondc_m` takes the same arguments and uses Maxwellian coupling conditions at the nodes instead (see [Macroscopic coupling conditions](../concepts/coupling-conditions.md)):

```matlab
global_netnondc_m(1, 1, 0.1, 100)
```

## Step 2: Run the kinetic reference solver

`kinetic_net_non` solves the scaled kinetic BGK equation on the same network and serves as a reference for the macroscopic solvers. Its signature is:

```matlab
kinetic_net_non(example, epsilon, tau, t_end, nx_inner, nv)
```

| Argument | Meaning |
|---|---|
| `example` | ID of the network topology |
| `epsilon` | Scaling parameter (Knudsen number) |
| `tau` | Relaxation parameter |
| `t_end` | Final time |
| `nx_inner` | Number of inner grid cells per edge |
| `nv` | Number of velocity cells on [-8, 8], optional, default 500 |

Run it with the same `tau`, `t_end` and `nx_inner` as above:

```matlab
kinetic_net_non(1, 0.1, 1, 0.1, 100)
```

!!! warning "Run time grows as epsilon gets small"
    The solver uses explicit upwind transport with time step `dt = epsilon*dx/8`. Halving `epsilon` doubles the number of time steps. Start with a moderate `epsilon` such as 0.1 before trying smaller values.

During long runs the solver writes a checkpoint every 10 minutes of wall-clock time and prints `Saving checkpoint at simulation time: ...`. The checkpoint goes to the same file as the final result. See [Kinetic BGK model and node coupling](../concepts/kinetic-model.md) for the model and scheme.

## Step 3: Find the result files

The file names are built from the arguments. With the calls above, `scr/Data/` contains:

| Solver | File |
|---|---|
| `global_netnondc_hf(1, 1, 0.1, 100)` | `Data/min_non_hfex1t0.1tau1nx100nv500testB.mat` |
| `global_netnondc_m(1, 1, 0.1, 100)` | `Data/min_non_mex1t0.1tau1nx100nv500.mat` |
| `kinetic_net_non(1, 0.1, 1, 0.1, 100)` | `Data/non_kinex1t0.1eps0.1tau1nx100nv500.mat` |

The default `nv = 500` appears in the name even if you leave it out. Running the same call again overwrites the file. To see which files exist:

```matlab
dir("Data/*.mat")
```

The naming patterns are listed in [Output files](../reference/output-files.md).

## Step 4: Load the results

Load a result file into a struct with `load`:

```matlab
mac = load("Data/min_non_hfex1t0.1tau1nx100nv500testB.mat");
kin = load("Data/non_kinex1t0.1eps0.1tau1nx100nv500.mat");
```

The macroscopic file contains `example`, `tau`, `t_end`, `nx_inner`, `nv`, `rhoI`, `uI`, `pI`, `z`, `rhoB`, `uB` and `pB`. The kinetic file contains `example`, `epsilon`, `tau`, `t_end`, `nx_inner`, `nv`, `rhoK`, `uK`, `pK` and `TK`.

The arrays `rhoI`, `uI`, `pI`, `z`, `rhoK`, `uK`, `pK` and `TK` all have `nx_inner + 2` rows and one column per edge. The first and last rows are the ghost cells at the two edge ends; rows `2:end-1` are the inner cells.

```matlab
size(mac.rhoI)   % [102 3] for nx_inner = 100 and three edges
```

To look at the density on all three edges over the inner cells:

```matlab
inner = 2:size(mac.rhoI, 1) - 1;
plot(mac.rhoI(inner, :))
legend("edge 1", "edge 2", "edge 3")
```

!!! note
    `rhoK`, `uK`, `pK` and `TK` are moments of the perturbation `f` in `F = M + epsilon*f`, computed at the final time. How to compare them with the macroscopic results is described in [Comparing kinetic and macroscopic results](../usage/comparing-results.md).

## Next steps

- [Running the solvers](../usage/index.md): which solver to use for which purpose.
- [Network representation](../concepts/network-topology.md): how `N`, `sign` and `ad` describe a network.
- [Adding a network example](../usage/custom-networks.md): define your own network.
