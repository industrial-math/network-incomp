# First run

This walkthrough runs the half-moment macroscopic solver and the kinetic reference solver on the same small network, then loads both result files and plots the densities edge by edge.

It assumes MATLAB is set up as described in [Getting started](index.md) and that the working directory is `scr/`. All solvers write their results to `Data/` relative to the working directory.

## The network used here

The walkthrough uses network example `1` from `setup_network_topology.m`. This network has one node and three edges. Each edge is parametrised on [0, 1] and starts at the node (x = 0). Its other end (x = 1) is an exterior boundary, and the boundary states there are:

| Edge | `pB` | `uB` | `rhoB` |
|------|------|------|--------|
| 1    | 1    | 0    | 1      |
| 2    | 1    | 0    | 1      |
| 3    | 2    | 0    | 1      |

All edges start from the same initial state, `rho = p = 1` and `u = 0`. The higher pressure at the end of edge 3 drives the flow through the junction. See [Network topology](../concepts/network-topology.md) and [Network examples](../reference/examples.md) for the other examples.

## Choose the parameters

Both solvers take the same network, final time and grid size. The kinetic solver also needs the scaling parameter `epsilon`. These values give a run that finishes quickly:

```matlab
example  = 1;
tau      = 1;     % diffusion coefficient (macroscopic) / relaxation parameter (kinetic)
t_end    = 0.5;   % final time
nx_inner = 50;    % inner grid cells per edge
epsilon  = 0.1;   % scaling parameter, kinetic solver only
```

The last argument `nv`, the number of velocity cells on [-8, 8], is optional in all three solvers and defaults to `500`. This walkthrough keeps the default.

## Run the macroscopic solver

```matlab
global_netnondc_hf(example, tau, t_end, nx_inner)
```

The solver first optimises the Robin parameters of the transmission conditions at the nodes. It prints one line per optimisation sweep:

```text
alpha sweep <k>: max. nodal spectral radius <r>, max. change in alpha <d>
```

The fields mean the following:

`alpha sweep <k>`
:   The sweep number. In each sweep, `fminsearch` optimises the Robin parameters node by node.

`max. nodal spectral radius <r>`
:   The largest spectral radius of the Robin iteration over all nodes after this sweep. This is the objective minimised at each node. A smaller value means the Schwarz iteration in the time loop converges faster.

`max. change in alpha <d>`
:   The largest change of any Robin parameter compared with the previous sweep.

The sweeps stop when this change drops below `1e-6`, or after 20 sweeps.

After the sweeps, the solver runs the time loop with time step `dt = dx`, so this example takes `round(t_end/dx) = 25` steps. In each step, a Schwarz iteration couples the edges. If that iteration has not converged after 100 iterations, MATLAB prints a warning; see [Troubleshooting](../troubleshooting.md). Otherwise the time loop prints nothing.

The result is written to:

```text
Data/min_non_hfex1t0.5tau1nx50nv500testB.mat
```

More details on the method are in [Schwarz iteration and Robin parameters](../concepts/domain-decomposition.md).

## Run the kinetic reference solver

```matlab
kinetic_net_non(example, epsilon, tau, t_end, nx_inner)
```

This solver uses explicit transport with time step `dt = epsilon*dx/8`. For the values above, that is about 2000 steps on a 500-point velocity grid, so the run takes noticeably longer than the macroscopic solver.

The solver prints nothing during normal operation. The exception is long runs: every 600 seconds of wall-clock time it writes a checkpoint and prints:

```text
Saving checkpoint at simulation time: <t>...
```

The final result is written to:

```text
Data/non_kinex1t0.5eps0.1tau1nx50nv500.mat
```

!!! warning "Small epsilon"
    The kinetic solver is deliberately implemented in a simple way to give accurate reference values. Because the time step scales with `epsilon`, runs become slow for small `epsilon`. See [Kinetic reference solver](../concepts/kinetic-solver.md).

## Load the results

Each file name is built by concatenating the arguments, so it is safest to rebuild it the same way the solvers do:

```matlab
nv = 500;
hf_file  = "Data/min_non_hfex" + example + "t" + t_end + "tau" + tau + "nx" + nx_inner + "nv" + nv + "testB.mat";
kin_file = "Data/non_kinex" + example + "t" + t_end + "eps" + epsilon + "tau" + tau + "nx" + nx_inner + "nv" + nv + ".mat";

hf  = load(hf_file);
kin = load(kin_file);
```

The two files contain the following variables:

| File | Variables |
|------|-----------|
| `global_netnondc_hf` result | `example`, `tau`, `t_end`, `nx_inner`, `nv`, `rhoI`, `uI`, `pI`, `z`, `rhoB`, `uB`, `pB` |
| `kinetic_net_non` result | `example`, `epsilon`, `tau`, `t_end`, `nx_inner`, `nv`, `rhoK`, `uK`, `pK`, `TK` |

The field arrays `rhoI`, `uI`, `pI`, `z`, `rhoK`, `uK`, `pK` and `TK` have `nx_inner + 2` rows and one column per edge. Row 1 and the last row are ghost cells at the two edge ends. Rows `2` to `nx_inner + 1` are the inner cells.

The macroscopic files store `uI` and `pI` as constant on each edge. These values come from the node coupling conditions; see [Coupling conditions](../concepts/coupling-conditions.md).

## Plot the density per edge

The edges are [0, 1] with cell width `dx = 1/nx_inner`. The plot below places the inner cells at their midpoints:

```matlab
nx_inner = hf.nx_inner;
dx    = 1 / nx_inner;
x     = ((1:nx_inner) - 0.5) * dx;   % midpoints of the inner cells
inner = 2:nx_inner+1;                % rows without ghost cells
nE    = size(hf.rhoI, 2);

tiledlayout(1, nE)
for iE = 1:nE
    nexttile
    plot(x, hf.rhoI(inner, iE), '-', x, kin.rhoK(inner, iE), '--')
    title("Edge " + iE)
    xlabel("x")
    ylabel("\rho")
end
legend("global\_netnondc\_hf", "kinetic\_net\_non")
```

On each edge, x = 0 is the junction and x = 1 is the exterior end.

## Next steps

- Run `global_netnondc_m(example, tau, t_end, nx_inner)` on the same network to compare with the Maxwellian node conditions. Its result is written to `Data/min_non_mex1t0.5tau1nx50nv500.mat` and contains the same variables. See [global_netnondc_m](../usage/global-netnondc-m.md).
- Repeat the kinetic run with smaller `epsilon` and compare it with the macroscopic result again.
- Note that the macroscopic solvers support only `example > 0`. Example `0` is handled by the kinetic solver and by `ex0_netnondc_hf(tau, t_end, nx_inner)`; see [Running the solvers](../usage/index.md).
