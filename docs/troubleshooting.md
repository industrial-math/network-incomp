# Troubleshooting

This page lists the warnings, errors and slow runs that follow from how the solvers in `src/` are written. For each one it explains the cause and what you can do about it.

| Symptom | Section |
|---|---|
| `Schwarz iteration did not converge after ... iterations` | [Schwarz iteration warning](#schwarz-iteration-did-not-converge) |
| `kinetic_net_non` takes very long | [Slow kinetic runs](#slow-kinetic-runs-for-small-epsilon) |
| Error when the results are saved | [Saving fails](#saving-fails) |
| `Unknown example. Choose 0, 1, 2, 3, 4 or 5.` | [Unknown example](#unknown-example) |
| A macroscopic solver called with `example = 0` | [Example 0 and the macroscopic solvers](#example-0-and-the-macroscopic-solvers) |
| 20 `alpha sweep` lines and the change in alpha stays large | [Alpha sweeps do not converge](#alpha-sweeps-do-not-converge) |

None of the limits and tolerances below are function arguments. To change one, edit the constant in the source file named in that section.

## Schwarz iteration did not converge

`global_netnondc_hf` and `global_netnondc_m` solve the edges separately in each time step and couple them with a Schwarz iteration. The iteration stops for one of two reasons:

- the change `dz` between two iterates drops to `1e-12 * max(1, max(abs(z(:))))` or below, or
- 100 iterations have been done.

After the iteration, the solver checks `dz` again. If it is still larger than `1e-8`, MATLAB prints:

```text
Warning: Schwarz iteration did not converge after 100 iterations (change 3.2e-05).
```

The warning does not stop the run. The solver uses the last iterate for that time step and goes on to the next one. Because the check happens in every time step, the warning can appear many times in one run.

The two thresholds are different. The stopping test is relative (`1e-12`), and the warning test is absolute (`1e-8`). So the iteration can reach 100 iterations without the warning, as long as the final change is at most `1e-8`.

`ex0_netnondc_hf` uses the same limit of 100 iterations, the same stop test and the same warning.

The Robin parameters chosen before the time loop control how fast the iteration converges. The `alpha sweep` lines printed at the start report the largest nodal spectral radius of the Robin iteration. The closer this value is to 1, the slower the iteration contracts at that node. See [Schwarz iteration and Robin parameters](concepts/domain-decomposition.md) for the details.

To allow more iterations, change the `100` in the `while i < 100 && ...` line of the time loop in `src/global_netnondc_hf.m` or `src/global_netnondc_m.m`.

## Slow kinetic runs for small epsilon

`kinetic_net_non` is written as a straightforward reference solver: explicit upwind transport on the full velocity grid. The header comment calls it deliberately naive and says it is slow for small `epsilon`. The time step follows the CFL condition:

```matlab
dt_kin = epsilon * dx / max(abs(v_min), abs(v_max));   % = epsilon*dx/8
```

With `dx = 1/nx_inner`, a run takes about `8 * t_end * nx_inner / epsilon` time steps. In each step, every edge works on an array of `nx_inner + 2` cells times `nv` velocities. The run time therefore grows with:

- `1/epsilon`,
- `t_end`,
- `nx_inner` (it enters twice: in the number of steps and in the work per step),
- `nv`,
- the number of edges of the example.

According to the header comment, a considerably faster approximation will be added to the repository later. The macroscopic solvers do not take `epsilon` and are not affected by this. See [Kinetic reference solver](concepts/kinetic-solver.md).

### Checkpoints

During a long run, `kinetic_net_non` saves the current moments every 600 s of wall-clock time (`save_interval_seconds = 600`) and prints:

```text
Saving checkpoint at simulation time: 0.412500...
```

The checkpoint is written in two steps:

1. The data is saved to `Data/tempnon_kinex<...>.mat`.
2. That file is moved over the final result file `Data/non_kinex<...>.mat`.

Because of this, an interruption while the file is being written does not leave a half-written result file. If you stop the run, `Data/non_kinex<...>.mat` holds the moments `rhoK`, `uK`, `pK`, `TK` from the last checkpoint.

Checkpoints and final results contain different variables:

- A checkpoint file contains the variable `time_kin`, which is the simulation time it was written at.
- The final save at the end of the run replaces the file and does not include `time_kin`.

If a loaded file contains `time_kin`, the run did not finish.

!!! note
    A checkpoint stores only moments, not the distribution `f`. The solver has no restart function. Each call starts again from the well-prepared initial distribution.

## Saving fails

All four solvers save their results with relative paths that start with `Data/`, for example `Data/min_non_hfex1t1tau1nx100nv500.mat`. For `ex0_netnondc_hf`, the path is `Data/non_hfex0...mat`. MATLAB resolves these paths against the current folder. For the save to work:

- the current folder must be `src/`, and
- `src/Data/` must exist. The repository keeps this folder with a placeholder file `src/Data/dummy`.

If you start a solver from another folder, for example after adding `src/` to the path with `addpath`, MATLAB looks for `Data/` in that other folder. If the folder is not there, `save` fails. Change to the `src/` folder before you run anything:

```matlab
cd path/to/network-incomp/src
```

!!! warning
    `global_netnondc_hf` and `global_netnondc_m` save only once, at the end. If the save fails, the whole computation is lost. `kinetic_net_non` first saves at its first checkpoint, 600 s into the run, or at the end if the run is shorter. Check the current folder before you start a long run.

See [Getting started](getting-started/index.md) and [Output files](reference/output-files.md).

## Unknown example

`setup_network_topology` accepts the example numbers 0, 1, 2, 3, 4 and 5. Any other value, including a non-integer such as `1.5`, stops the run with:

```text
Unknown example. Choose 0, 1, 2, 3, 4 or 5.
```

All three solvers call `setup_network_topology` first, so this error appears right at the start. [Network examples](reference/examples.md) lists the built-in networks. To add your own network, see [Adding a network](extending/add-network.md).

## Example 0 and the macroscopic solvers

Example 0 is a single node joining two edges. The headers of `global_netnondc_hf` and `global_netnondc_m` state that only `example > 0` (junctions of three edges) is supported and that example 0 has its own solver. That solver is `ex0_netnondc_hf(tau, t_end, nx_inner, nv)`.

The macroscopic solvers accept only networks in which every node has exactly three edges. Right after `setup_network_topology` they check every node and stop with an error such as

```text
Node 1 of example 0 has 2 edges. global_netnondc_hf supports only nodes with exactly three edges.
```

(identifier `global_netnondc_hf:notThreeEdges` or `global_netnondc_m:notThreeEdges`). Use example 0 with `kinetic_net_non` or `ex0_netnondc_hf`. For your own network, give every node exactly three edges, see [Adding a network](extending/add-network.md).

## Alpha sweeps do not converge

Before the time loop, the macroscopic solvers optimise the Robin parameters one node at a time with `fminsearch`. They do at most 20 sweeps over all nodes. After each sweep they print one line:

```text
alpha sweep 3: max. nodal spectral radius 4.12e-01, max. change in alpha 2.35e-07
```

The sweeps stop early when the largest change in alpha falls below `1e-6`. If that never happens, the loop ends after sweep 20 without a warning, and the solver continues with the parameters from the last sweep. You can recognise this case in the output: there are 20 lines, and the last one shows a change in alpha of `1e-6` or more.

Each `fminsearch` call uses these options:

```matlab
optimset('TolX', 1e-10, 'TolFun', 1e-8, 'MaxFunEvals', 5000, 'MaxIter', 5000)
```

If `fminsearch` reaches these limits, it may print its own message.

Parameters that are not fully converged can still be usable. What matters for the time loop is the reported nodal spectral radius, because it controls how fast the Schwarz iteration converges. If you also see [Schwarz iteration warnings](#schwarz-iteration-did-not-converge), the parameters are the first thing to look at.

To allow more sweeps or use a different tolerance, edit `for sweep = 1:20` and `if dalpha < 1e-6, break; end` in `src/global_netnondc_hf.m` or `src/global_netnondc_m.m`. See [Schwarz iteration and Robin parameters](concepts/domain-decomposition.md) for how the optimisation works.
