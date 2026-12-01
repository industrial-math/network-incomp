# global_netnondc_hf

`global_netnondc_hf` solves the diffusion limit of the kinetic model on a network. It computes the node coupling with the half-moment approximation in [couplinghf](coupling-functions.md) and writes the result to a `.mat` file in `Data/`.

## Syntax

```matlab
global_netnondc_hf(example, tau, t_end, nx_inner)
global_netnondc_hf(example, tau, t_end, nx_inner, nv)
```

The function has no return values. All results go to the [output file](#output-file).

!!! warning "Working directory"
    The results are saved to the relative path `Data/`. Call the function with `scr/` as the current folder. See [Installation and requirements](../getting-started/index.md).

## What it does

The function solves a convection-diffusion equation for

$$
z = p - a^2 \rho
$$

on every edge of the network. At the nodes, optimized Robin transmission conditions couple the edges, and a Schwarz domain-decomposition iteration solves the coupled problem. The coupling data at the nodes comes from half-range velocity moments of the kinetic boundary distributions. The function passes the 0th, 1st and 2nd moments to `couplinghf`.

The steps, in the order the code runs them:

1. Load the network and boundary data with [setup_network_topology](setup-network-topology.md).
2. Build the linearized kinetic boundary and initial distributions on the velocity grid.
3. Compute their half-range moments `g = [rho1; u1; p1]`.
4. Call `couplinghf(example, g, nE, nN, N)`, which returns a constant pressure, velocity and density per edge.
5. Set Dirichlet values for `z` at the exterior edge ends.
6. Optimize the Robin parameters node by node.
7. Build and factorize one tridiagonal system per edge. The scheme uses implicit Euler in time and central differences in space.
8. Run the time loop with a Schwarz iteration in every step.
9. Recover the density `rhoI = (pI - z) / a^2` and save the results.

The background is described in [Macroscopic limit and Schwarz iteration](../concepts/macroscopic-limit.md) and [Junction coupling conditions](../concepts/coupling-conditions.md).

## Arguments

Every argument must be a scalar `double`. The `arguments` block in the function enforces this.

| Argument | Meaning | Default |
|---|---|---|
| `example` | ID of the network topology. See [setup_network_topology](setup-network-topology.md). | required |
| `tau` | Diffusion coefficient | required |
| `t_end` | Final time | required |
| `nx_inner` | Number of inner grid cells per edge. Each edge is the interval [0, 1]. | required |
| `nv` | Number of velocity cells on [-8, 8] | `500` |

### Supported examples

The function supports only `example > 0`. These are the networks whose junctions each have three edges (examples 1 to 5).

According to the function header, example 0 (two edges at one node) has its own solver. That solver is not one of the functions in `scr/`.

## Fixed internal parameters

The following values are constants in the code and cannot be changed through arguments.

| Quantity | Value | Purpose |
|---|---|---|
| `delta_2` | `2.9155` | Constant in the Robin transmission conditions |
| `a` | `sqrt(3)` | Sound speed in `z = p - a^2*rho` |
| Edge domain | [0, 1] | Same for every edge |
| Ghost cells | 1 at each edge end | Arrays have `nx_inner + 2` rows |
| `dx` | `1 / nx_inner` | Grid spacing |
| Time step | `dt = dx` | Number of steps is `round(t_end/dx)` |
| Velocity grid | `nv` cell midpoints on [-8, 8] | Used for the boundary distributions and their moments |
| Initial state | `rho = 1`, `u = 0`, `p = 1` on every edge | |
| Robin parameter start value | `1` for every edge and node | |
| Optimizer | `fminsearch` with `TolX = 1e-10`, `TolFun = 1e-8`, `MaxFunEvals = 5000`, `MaxIter = 5000` | Minimizes the nodal spectral radius |
| Alpha sweeps | at most 20 | Stops early when the largest change in alpha is below `1e-6` |
| Schwarz iteration | at most 100 iterations per time step | Stops when the change in `z` is at most `1e-12 * max(1, max(abs(z)))` |
| Schwarz warning threshold | `1e-8` | See [Warnings](#warnings) |

## Console output

The function prints one line for each Gauss-Seidel sweep of the Robin parameter optimization:

```text
alpha sweep 1: max. nodal spectral radius <value>, max. change in alpha <value>
```

Each line contains:

- the largest spectral radius over all nodes that `fminsearch` reached in this sweep;
- the largest absolute change of any Robin parameter compared with the previous sweep.

The function prints nothing during the time loop.

## Warnings

After each time step, the function checks the change in `z` from the last Schwarz iteration. If that change is still larger than `1e-8`, it issues this warning:

```text
Schwarz iteration did not converge after <i> iterations (change <dz>).
```

The run then continues with the next time step. See [Troubleshooting](../troubleshooting.md).

## Output file

The results are saved to:

```text
Data/min_non_hfex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>testB.mat
```

For example, the call `global_netnondc_hf(1, 1, 0.5, 100)` writes `Data/min_non_hfex1t0.5tau1nx100nv500testB.mat`.

If a file with the same parameters already exists, it is overwritten.

### Saved variables

In the table, `nE` is the number of edges of the chosen example.

| Variable | Shape | Content |
|---|---|---|
| `example`, `tau`, `t_end`, `nx_inner`, `nv` | scalar | The input arguments |
| `rhoI` | `(nx_inner+2) × nE` | Density at the final time, including ghost cells |
| `uI` | `(nx_inner+2) × nE` | Velocity from `couplinghf`, constant along each edge |
| `pI` | `(nx_inner+2) × nE` | Pressure from `couplinghf`, constant along each edge |
| `z` | `(nx_inner+2) × nE` | `p - a^2*rho` at the final time, including ghost cells |
| `rhoB`, `uB`, `pB` | `1 × nE` | Boundary data from `setup_network_topology` |

Each column belongs to one edge. Row 1 is the ghost cell at `x = 0`, and the last row is the ghost cell at `x = 1`. The inner cells are rows `2:end-1`.

## Example

```matlab
cd scr
global_netnondc_hf(1, 1, 0.5, 100)          % nv = 500

S = load("Data/min_non_hfex1t0.5tau1nx100nv500testB.mat");
plot(S.rhoI(2:end-1, :))                     % inner cells, one line per edge
legend("edge " + (1:size(S.rhoI, 2)))
```

## Dependencies

- [setup_network_topology](setup-network-topology.md)
- [couplinghf](coupling-functions.md)

## See also

- [global_netnondc_m](global-netnondc-m.md): the same solver, with Maxwellian coupling through `couplingm`
- [kinetic_net_non](kinetic-net-non.md): the kinetic reference solver
- [Output files](output-files.md)
