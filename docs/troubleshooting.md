# Troubleshooting

This page lists problems you can run into when you run the solvers in `scr/`. For each one it explains the cause in the code and what to do about it.

| Symptom | Section |
| --- | --- |
| The run finishes, but saving the `.mat` file fails | [Results cannot be saved](#results-cannot-be-saved) |
| `Unknown example. Choose 0, 1, 2, 3, 4 or 5.` | [Unknown example](#unknown-example) |
| A macroscopic solver fails for `example = 0` | [Macroscopic solvers and example 0](#macroscopic-solvers-and-example-0) |
| `Schwarz iteration did not converge after ...` | [Schwarz iteration did not converge](#schwarz-iteration-did-not-converge) |
| `kinetic_net_non` runs for a very long time | [Slow kinetic runs](#slow-kinetic-runs) |
| You are unsure what the `alpha sweep ...` lines mean | [Reading the alpha sweep output](#reading-the-alpha-sweep-output) |

## Results cannot be saved

All three solvers write their results to a path relative to the current MATLAB folder:

```matlab
dataname = "Data/non_kinex" + example + ...   % kinetic_net_non
dataname = "Data/min_non_hfex" + example + ... % global_netnondc_hf
dataname = "Data/min_non_mex" + example + ...  % global_netnondc_m
```

The code does not create the `Data/` folder. If the current folder has no `Data/` subfolder, `save` fails. The macroscopic solvers save only once, after the last time step, so the error appears after the full computation and the results are lost. `kinetic_net_non` first saves at the first checkpoint, after 600 seconds of wall-clock time, or at the end if the run is shorter.

The repository already contains `scr/Data/`. Run the solvers with `scr/` as the current folder:

```bash
git clone https://github.com/industrial-math/network-incomp.git
cd network-incomp/scr
```

Then start MATLAB in this folder, or change to it inside MATLAB with `cd`. Working from `scr/` also puts the helper functions (`setup_network_topology`, `couplinghf`, `couplingm`) on the path. See [Getting started](getting-started/index.md).

!!! warning "Results are overwritten"
    The file name is built only from the input arguments. If you repeat a run with the same arguments, the earlier file in `Data/` is replaced without a warning. To keep earlier results, rename or move them first.

## Unknown example

`setup_network_topology` accepts only the examples 0 to 5. Any other value of `example` stops the run with:

```text
Unknown example. Choose 0, 1, 2, 3, 4 or 5.
```

The comparison is exact (`example == 1`, ...), so a non-integer value such as `1.5` gives the same error. The available networks are listed in [Network examples](reference/network-examples.md). To add your own network, see [Adding a network example](usage/custom-networks.md).

## Macroscopic solvers and example 0

The headers of `global_netnondc_hf` and `global_netnondc_m` state:

> Only example > 0 is supported (junctions of three edges); example 0 has its own solver.

The solvers do not check this themselves. Example 0 is a single node with two edges, while parts of the macroscopic solvers assume nodes with three edges. One example is the fixed size of the nodal coupling terms:

```matlab
Cij = zeros(3, 3, nN);
```

A call with `example = 0` therefore does not give a valid result. In the current code it stops with a MATLAB size-mismatch error before any file is saved. In `global_netnondc_m` the error comes from `couplingm`. In `global_netnondc_hf` it comes later, after the `alpha sweep` lines have been printed.

The solver for example 0 that the header mentions is not part of this repository. The kinetic reference solver `kinetic_net_non` supports example 0: it uses a two-edge transmission matrix `C3` for this case.

## Schwarz iteration did not converge

In every time step, the macroscopic solvers couple the edges with a Schwarz iteration (see [Diffusion-limit solver and Schwarz iteration](concepts/diffusion-limit-solver.md)). The iteration runs while both of these conditions hold:

- fewer than 100 iterations have been done, and
- the largest change in `z` between two iterations is greater than `1e-12 * max(1, max(abs(z(:))))`.

If the last change is still greater than `1e-8` when the loop ends, the solver prints:

```text
Warning: Schwarz iteration did not converge after 100 iterations (change 3.2e-07).
```

The numbers in this message are only an illustration.

The warning does not stop the run. The solver continues with the current iterate and goes on to the next time step. The warning can appear once per time step, so a run can print it many times.

The convergence speed depends on the optimized Robin parameters `alpha_opt`. These parameters are chosen to make the nodal spectral radius small. If you see this warning, check the `alpha sweep` lines printed at the start of the run (see the next section). A maximum nodal spectral radius close to or above 1 means that the iteration contracts slowly or not at all. The quantities that enter this optimization are `tau`, the grid size `dx = 1/nx_inner`, the time step `dt = dx`, and the coupled velocities `uI`.

## Reading the alpha sweep output

Before the time loop starts, `global_netnondc_hf` and `global_netnondc_m` optimize the Robin parameters node by node with `fminsearch`. They repeat this in sweeps over all nodes. After each sweep they print one line:

```text
alpha sweep 3: max. nodal spectral radius 1.23e-01, max. change in alpha 4.56e-07
```

The numbers in this line are only an illustration. The fields mean:

max. nodal spectral radius
:   The largest value, over all nodes, of the spectral radius of the Robin iteration matrix at that node. `fminsearch` minimizes this value. A value well below 1 means that the Schwarz iteration contracts quickly near that node.

max. change in alpha
:   The largest absolute change of any entry of `alpha_opt` compared to the previous sweep. In the first sweep, the change is measured from the start value 1.

The sweeps stop when the change in alpha is below `1e-6`, or after 20 sweeps. If you see 20 lines and the last change is still `1e-6` or larger, the parameters have not settled. The solver still continues with the values from the last sweep.

`fminsearch` runs with `TolX = 1e-10`, `TolFun = 1e-8` and at most 5000 function evaluations and iterations per node. MATLAB may print its own `fminsearch` messages, for example when one of these limits is reached.

## Slow kinetic runs

`kinetic_net_non` is deliberately simple. It uses explicit first-order upwind transport on the full velocity grid, so that it gives accurate reference values. The time step follows from the CFL condition:

```matlab
dt_kin = epsilon * dx / max(abs(v_min), abs(v_max));   % = epsilon * dx / 8
```

With `dx = 1/nx_inner`, a run needs about `8 * nx_inner * t_end / epsilon` time steps. Each step works on all `nx_inner + 2` cells, `nv` velocities and `nE` edges. The run time therefore grows in proportion to `1/epsilon`, `nx_inner`, `nv`, `nE` and `t_end`. The cost per step also grows with `nx_inner`.

To get faster runs:

- reduce `nx_inner` or `nv`. `nv` is the optional sixth argument and defaults to 500.
- test your setup with a larger `epsilon` or a shorter `t_end` before you start long runs.

The relaxation step is implicit in `f`, so the restriction on the time step comes only from the transport step. The file header notes that a considerably faster approximation is planned for the repository.

### Checkpoints

During a run, `kinetic_net_non` saves a checkpoint every 600 seconds of wall-clock time:

1. It computes the moments `rhoK`, `uK`, `TK` and `pK` from the current distribution.
2. It saves them, together with `time_kin`, to `Data/tempnon_kinex...mat`.
3. It moves this file over the result file `Data/non_kinex...mat`.

It also prints the current simulation time:

```text
Saving checkpoint at simulation time: 0.412000...
```

You can use the checkpoint to follow a long run, or to inspect an interrupted run. To tell a checkpoint from a final result, look for the `time_kin` variable. Only a checkpoint file contains it. The final save at the end of the run replaces the file with one that contains no `time_kin`:

```matlab
S = load("Data/non_kinex1t1eps0.01tau1nx100nv500.mat");
isfield(S, "time_kin")   % true: checkpoint, false: completed run
```

!!! note
    A checkpoint contains only the moments, not the distribution `f`. The code has no option to resume a run from a checkpoint.

The file layouts are described in [Output files](reference/output-files.md).
