# Troubleshooting

This page covers problems that follow directly from how the solvers in `scr/` are written. For each problem it describes what you see, why it happens and what to do about it.

| Symptom | Section |
| --- | --- |
| `save` fails at the end of a run, or a run finishes without a result file | [Results cannot be saved](#results-cannot-be-saved) |
| `Unknown example. Choose 0, 1, 2, 3, 4 or 5.` | [Unknown example](#unknown-example) |
| Macroscopic solver stops with an error for `example = 0` | [Example 0 in the macroscopic solvers](#example-0-in-the-macroscopic-solvers) |
| `Schwarz iteration did not converge after ... iterations` | [Schwarz iteration does not converge](#schwarz-iteration-does-not-converge) |
| 20 lines of `alpha sweep ...` output | [Alpha sweeps reach the 20-sweep limit](#alpha-sweeps-reach-the-20-sweep-limit) |
| `kinetic_net_non` runs for hours | [Long kinetic runs and checkpoints](#long-kinetic-runs-and-checkpoints) |
| Error from the `arguments` block when a solver is called | [Argument validation errors](#argument-validation-errors) |

## Results cannot be saved

**What you see.** A solver runs and then MATLAB reports that `save` cannot write the file `Data/...mat`. No result file appears.

**Why.** All three solvers write their results to a path relative to the current folder, for example:

```matlab
dataname = "Data/min_non_mex" + example + "t" + t_end + ...;
save(dataname, ...);
```

The folder `Data/` exists only inside `scr/` (it is kept in the repository by the file `scr/Data/dummy`). If MATLAB's current folder is anything other than `scr/`, `Data/` is usually missing and `save` fails. This also happens when you add `scr/` to the MATLAB path with `addpath` and call the solvers from another folder. The functions are found, but the relative path still points to the wrong place.

**Fix.** Change to `scr/` before you start a run and check that `Data/` is there:

```matlab
cd path/to/network-incomp/scr
isfolder("Data")   % must return true
```

!!! warning "Check this before long runs"
    `global_netnondc_hf` and `global_netnondc_m` save only once, at the very end. `kinetic_net_non` saves for the first time at its first checkpoint, after 600 seconds of wall-clock time, or at the end. If the current folder is wrong, you only find out after this time has passed, and the computation is lost.

See [Installation and requirements](getting-started/index.md) and [Output files](reference/output-files.md).

## Unknown example

**What you see.**

```text
Unknown example. Choose 0, 1, 2, 3, 4 or 5.
```

**Why.** Every solver first calls `setup_network_topology(example)`. That function only knows the example IDs 0, 1, 2, 3, 4 and 5 and raises this error for any other value. The argument check only requires `example` to be a scalar `double`. Values such as `6` or `1.5` therefore pass the check and fail here.

**Fix.** Use one of the built-in IDs, which are described in [Networks, edges and nodes](concepts/network-topology.md). To use a different network, add a new branch to `setup_network_topology.m` as described in [Adding a network example](guides/add-network.md).

## Example 0 in the macroscopic solvers

**What you see.** `global_netnondc_hf(0, ...)` or `global_netnondc_m(0, ...)` stops with an error about mismatched array sizes.

**Why.** The headers of both macroscopic solvers state:

> Only example > 0 is supported (junctions of three edges); example 0 has its own solver.

Example 0 consists of two edges meeting at one node. The macroscopic solvers assume three edges per node:

- In `global_netnondc_hf`, the constant coupling terms are stored in `Cij = zeros(3, 3, nN)`. For a node with two edges, the computed block is 2×2 and does not fit into this array.
- In `global_netnondc_m`, the coupling data `g = [u1; p1]` has two rows. The `example == 0` branch of `couplingm` copies three entries per edge from it (`b(1:3,1) = g(:,1)`), which fails.

The separate solver for example 0 mentioned in the header is not one of the files in `scr/`.

**Fix.** Use examples 1 to 5 with the macroscopic solvers. The kinetic reference solver `kinetic_net_non` does support example 0. It uses full transmission between the two edges in that case.

## Schwarz iteration does not converge

**What you see.** During a run of `global_netnondc_hf` or `global_netnondc_m`, MATLAB prints the following warning, possibly for many time steps:

```text
Warning: Schwarz iteration did not converge after 100 iterations (change 3.2e-06).
```

The numbers vary.

**Why.** In every time step, the edges are solved independently and coupled through Robin conditions at the nodes. This Schwarz iteration repeats until one of two conditions holds:

- The maximum change in `z` between two iterates is at most `1e-12 * max(1, max(abs(z(:))))`.
- 100 iterations have been done.

After the loop, the warning is issued if the last change is still larger than `1e-8`. The run does not stop. It continues with the current iterate, and the result file is written as usual. The results of a run with this warning are therefore less accurate in the affected time steps.

**What to check.**

- Look at the `alpha sweep` lines printed before the time loop. They report the largest nodal spectral radius of the Robin iteration for the optimized parameters. A value close to 1 means that the iteration reduces the error only slowly, so 100 iterations may not be enough.
- The time step is `dt = dx = 1/nx_inner`. Both the transmission factors and the optimized Robin parameters depend on `nx_inner`, `tau` and the edge velocities from the coupling step. A run with different `nx_inner` or `tau` behaves differently.
- The iteration limit and the tolerances are constants in the `while` condition of the time loop. There is no argument for them. To change them, edit the solver file.

See [Macroscopic limit and Schwarz iteration](concepts/macroscopic-limit.md).

## Alpha sweeps reach the 20-sweep limit

**What you see.** Before the time loop starts, the macroscopic solvers print one line per sweep:

```text
alpha sweep 1: max. nodal spectral radius 1.23e-01, max. change in alpha 4.56e-01
alpha sweep 2: ...
```

If you see 20 such lines and the last one still reports a change in alpha of `1e-6` or more, the optimization stopped at its sweep limit.

**Why.** The Robin parameters `alpha_opt` are optimized node by node with `fminsearch`. After each node, the transmission factors of the inner edges are updated. This Gauss-Seidel sweep over the nodes is repeated until the largest change in alpha falls below `1e-6`, or until 20 sweeps have been done. When the limit is reached, no warning is issued. The solver continues with the parameters from the last sweep.

**What it means.** The parameters are then not fully converged, but they are still used for the Robin conditions. They only affect how fast the Schwarz iteration converges. Whether this matters shows up in the time loop: if no `Schwarz iteration did not converge` warning follows, the iteration still reached its tolerance.

The sweep limit (`for sweep = 1:20`), the stopping threshold (`1e-6`) and the `fminsearch` options (`TolX` 1e-10, `TolFun` 1e-8, `MaxFunEvals` and `MaxIter` 5000) are constants in the solver files.

## Long kinetic runs and checkpoints

**What you see.** `kinetic_net_non` runs for a very long time, especially for small `epsilon`.

**Why.** The header of `kinetic_net_non.m` says that the solver is implemented "in a deliberately naive way (explicit upwind transport with dt ~ epsilon*dx, full velocity grid) to obtain accurate reference values. It is therefore slow for small epsilon." The time step is

```matlab
dt_kin = epsilon * dx / max(abs(v_min), abs(v_max));   % = epsilon / (8 * nx_inner)
```

so the number of time steps is about `8 * t_end * nx_inner / epsilon`. Each step works on the full array `f` of size `(nx_inner+2) × nv × nE`. For example, `t_end = 1`, `nx_inner = 100` and `epsilon = 0.01` give about 80 000 time steps. Halving `epsilon` or doubling `nx_inner` doubles the number of steps.

The header also notes that a considerably faster approximation is work in progress and is not yet in the repository.

### Recovering partial results

Every 600 seconds of wall-clock time, the solver writes a checkpoint and prints:

```text
Saving checkpoint at simulation time: 0.412500...
```

The checkpoint is first saved to `Data/tempnon_kinex<...>.mat` and then moved to the final file name `Data/non_kinex<...>.mat`. If you interrupt the run, for example with ++ctrl+c++, the final file holds the moments from the last checkpoint.

A checkpoint file contains the same variables as the final result plus `time_kin`, the simulation time that was reached. The final save does not include `time_kin`, so you can tell the two apart:

```matlab
S = load("Data/non_kinex1t1eps0.01tau1nx100nv500.mat");
if isfield(S, "time_kin")
    fprintf("Checkpoint: simulation time %g of %g\n", S.time_kin, S.t_end);
else
    disp("Complete run");
end
```

!!! note "Checkpoints cannot be resumed"
    A checkpoint stores only the moments `rhoK`, `uK`, `pK` and `TK`, not the distribution `f`. A run cannot be continued from a checkpoint. After an interruption, the run has to start again from `t = 0`.

!!! warning "Existing results are overwritten"
    The checkpoint uses the same final file name as a complete run. If you start a new run with the same `example`, `t_end`, `epsilon`, `tau`, `nx_inner` and `nv`, its first checkpoint replaces an earlier complete result. Rename or move result files you want to keep before you start a run with the same parameters.

See [kinetic_net_non](reference/kinetic-net-non.md) and [Output files](reference/output-files.md).

## Argument validation errors

**What you see.** MATLAB stops immediately when you call a solver and reports an error for one of the input arguments. No computation starts.

**Why.** The solvers declare their inputs in an `arguments` block. These inputs must be scalar `double` values (size `(1,1)`):

| Function | Validated as scalar `double` |
| --- | --- |
| `kinetic_net_non` | `example`, `epsilon`, `tau`, `t_end`, `nx_inner` |
| `global_netnondc_hf` | `example`, `tau`, `t_end`, `nx_inner`, `nv` |
| `global_netnondc_m` | `example`, `tau`, `t_end`, `nx_inner`, `nv` |

Passing a vector, for example to run several values of `epsilon` at once, is rejected:

```matlab
kinetic_net_non(1, [0.1 0.05], 1, 1, 100)   % fails: epsilon must be 1-by-1
```

**Fix.** Call the solver once per parameter value in a loop:

```matlab
for epsilon = [0.1 0.05 0.025]
    kinetic_net_non(1, epsilon, 1, 1, 100);
end
```

!!! note
    In `kinetic_net_non`, `nv` has a default of 500 but no size or type check. A non-scalar `nv` is not rejected at the start. Pass a single number.
