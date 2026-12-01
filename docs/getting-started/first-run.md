# First run

This page walks through one complete run on network example 1: the kinetic reference solution, then the two macroscopic limit solvers, then a plot that compares the densities on each edge.

Before you start, get the code and open MATLAB in `scr/`, as described in [Installation and requirements](index.md). All solvers write their results to the relative folder `Data/`, so the current folder must be `scr/`.

## The network: example 1

Example 1 is a single junction with three edges. In `setup_network_topology.m` it is defined as:

| Quantity | Value |
|---|---|
| Edges `nE` | 3 |
| Nodes `nN` | 1 |
| `N{1}.iE` | `[1 2 3]` |
| `N{1}.sign` | `[1 1 1]`: every edge starts at the junction (x = 0) |
| `N{1}.ad` | `[0 0 0]`: every edge has an exterior end |
| `pB` | `[1 1 2]` |
| `uB` | `[0 0 0]` |
| `rhoB` | `[1 1 1]` |

Each edge is the interval [0, 1]. The junction is at x = 0, and the boundary state `(rhoB, uB, pB)` is imposed at the exterior end x = 1. All edges start from rho = 1, u = 0, p = 1. Edge 3 has a higher boundary pressure (2) than edges 1 and 2 (1), and this difference drives the solution.

```mermaid
graph LR
    B1(["exterior end<br/>p = 1"]) --- |edge 1| J((junction))
    B2(["exterior end<br/>p = 1"]) --- |edge 2| J
    B3(["exterior end<br/>p = 2"]) --- |edge 3| J
```

For the other built-in networks, see [Networks, edges and nodes](../concepts/network-topology.md).

## Choose the parameters

This walkthrough uses the following values. They are not defaults of the code. They were chosen so that the run finishes quickly.

| Argument | Value | Meaning |
|---|---|---|
| `example` | `1` | network topology |
| `epsilon` | `0.1` | scaling parameter (Knudsen number), kinetic solver only |
| `tau` | `1` | relaxation parameter (kinetic) / diffusion coefficient (macroscopic) |
| `t_end` | `0.1` | final time |
| `nx_inner` | `100` | inner grid cells per edge |
| `nv` | omitted | number of velocity cells on [-8, 8]; defaults to `500` |

## Step 1: kinetic reference solution

The kinetic solver `kinetic_net_non` solves the scaled BGK equation on every edge, with kinetic coupling conditions at the junction:

```matlab
kinetic_net_non(1, 0.1, 1, 0.1, 100)
```

A normal run prints nothing. The solver only prints a line when it writes a checkpoint, which happens after 600 seconds of wall-clock time:

```text
Saving checkpoint at simulation time: <time>...
```

!!! warning "The kinetic solver is slow for small epsilon"
    The kinetic solver is deliberately naive so that it gives accurate reference values. It uses explicit upwind transport on the full velocity grid, with the time step

    `dt = epsilon * dx / 8`

    The number of time steps is about `8 * t_end / (epsilon * dx)`. It grows in proportion to `1/epsilon` and to `nx_inner`. With the values above, that is about 800 steps. With `epsilon = 0.001` it is about 80 000 steps. Start with a moderate `epsilon` and make it smaller step by step. During long runs, the solver writes a checkpoint to its output file every 10 minutes. See [Troubleshooting](../troubleshooting.md).

## Step 2: macroscopic limit solvers

The two macroscopic solvers solve the diffusion limit for `z = p - a^2*rho` on every edge. They differ only in how the junction coupling is derived. `global_netnondc_hf` uses the half-moment approximation (`couplinghf`). `global_netnondc_m` uses Maxwellian node conditions (`couplingm`). Neither solver takes `epsilon`.

```matlab
global_netnondc_hf(1, 1, 0.1, 100)
global_netnondc_m(1, 1, 0.1, 100)
```

Before the time loop, each solver optimizes the Robin parameters at the nodes in up to 20 Gauss-Seidel sweeps. After each sweep it prints a line in this format:

```text
alpha sweep 1: max. nodal spectral radius <value>, max. change in alpha <value>
alpha sweep 2: max. nodal spectral radius <value>, max. change in alpha <value>
```

The sweeps stop when the largest change in alpha is below `1e-6`. The spectral radius is the convergence factor of the Schwarz iteration at the node, so smaller values mean faster convergence.

During the time loop, the Schwarz iteration runs at most 100 iterations per time step. If it has not settled by then, MATLAB prints:

```text
Warning: Schwarz iteration did not converge after <i> iterations (change <dz>).
```

The macroscopic time step is `dt = dx`. With `nx_inner = 100` and `t_end = 0.1`, this gives 10 time steps.

For background on the iteration, see [Macroscopic limit and Schwarz iteration](../concepts/macroscopic-limit.md) and [Junction coupling conditions](../concepts/coupling-conditions.md).

## Step 3: the output files

Each solver builds its file name from its arguments. After the three calls above, `Data/` contains:

| Solver | File |
|---|---|
| `kinetic_net_non` | `Data/non_kinex1t0.1eps0.1tau1nx100nv500.mat` |
| `global_netnondc_hf` | `Data/min_non_hfex1t0.1tau1nx100nv500testB.mat` |
| `global_netnondc_m` | `Data/min_non_mex1t0.1tau1nx100nv500.mat` |

A new run with the same parameters overwrites the file.

The variables relevant for a first comparison are:

| File | Variables |
|---|---|
| kinetic | `rhoK`, `uK`, `pK`, `TK` (moments of the perturbation f), plus `example`, `epsilon`, `tau`, `t_end`, `nx_inner`, `nv` |
| macroscopic | `rhoI`, `uI`, `pI`, `z`, plus `example`, `tau`, `t_end`, `nx_inner`, `nv`, `rhoB`, `uB`, `pB` |

All field arrays have `nx_inner + 2` rows and one column per edge. Row 1 and the last row are ghost cells at x = 0 and x = 1. Rows `2:end-1` are the inner cells. See [Output files](../reference/output-files.md) for the full list.

## Step 4: load and plot

The following script loads the three files and plots the kinetic density `rhoK` against the macroscopic densities `rhoI` on the inner cells of each edge:

```matlab
kin = load("Data/non_kinex1t0.1eps0.1tau1nx100nv500.mat");
hf  = load("Data/min_non_hfex1t0.1tau1nx100nv500testB.mat");
m   = load("Data/min_non_mex1t0.1tau1nx100nv500.mat");

nx_inner = kin.nx_inner;
inner = 2:nx_inner+1;                          % drop the two ghost cells
x = linspace(0.5/nx_inner, 1 - 0.5/nx_inner, nx_inner);   % uniform grid on [0,1] for plotting

nE = size(kin.rhoK, 2);
figure;
for iE = 1:nE
    subplot(1, nE, iE);
    plot(x, kin.rhoK(inner, iE), '-',  ...
         x, hf.rhoI(inner, iE),  '--', ...
         x, m.rhoI(inner, iE),   ':', 'LineWidth', 1.5);
    title("Edge " + iE);
    xlabel('x  (junction at x = 0)');
    ylabel('\rho');
    legend('kinetic', 'macroscopic (hf)', 'macroscopic (m)', 'Location', 'best');
end
```

The x-axis follows the orientation of example 1: the junction is at x = 0 and the exterior end is at x = 1 on every edge.

## Next steps

- Repeat the kinetic run with smaller `epsilon` to see how it approaches the macroscopic limit: [Comparing kinetic and macroscopic results](../guides/compare-kinetic-macroscopic.md).
- Try the larger networks, examples 2 to 5. Example 0 (two edges) is only supported by `kinetic_net_non`. The macroscopic solvers require `example > 0`.
- Look up all arguments and fixed settings: [kinetic_net_non](../reference/kinetic-net-non.md), [global_netnondc_hf](../reference/global-netnondc-hf.md), [global_netnondc_m](../reference/global-netnondc-m.md).
