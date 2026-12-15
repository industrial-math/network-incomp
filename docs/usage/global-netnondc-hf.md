# global_netnondc_hf

`global_netnondc_hf` solves the macroscopic diffusion limit of the kinetic model on a network. The coupling data at the nodes comes from the half-moment approximation in `couplinghf.m`. This page covers the arguments, what the function prints while it runs, and the file it writes.

## What it does

On every edge, the function solves a convection-diffusion equation for

$$
z = p - a^2 \rho, \qquad a = \sqrt{3}.
$$

The edges are coupled at the nodes by optimized Robin transmission conditions. The coupled problem is solved with a Schwarz domain-decomposition iteration in each time step. The pressure and velocity on each edge come from the node coupling conditions computed by [`couplinghf`](../concepts/coupling-conditions.md). That function takes the 0th, 1st and 2nd half-range velocity moments of the kinetic boundary distributions as input.

Use this solver to compare the half-moment coupling with the Maxwellian coupling of [`global_netnondc_m`](global-netnondc-m.md). You can also compare it with the kinetic reference [`kinetic_net_non`](kinetic-net-non.md).

Dependencies: `setup_network_topology.m`, `couplinghf.m`.

## Signature

```matlab
global_netnondc_hf(example, tau, t_end, nx_inner)
global_netnondc_hf(example, tau, t_end, nx_inner, nv)
```

The function has no return value. The results are written to a `.mat` file in `Data/`.

## Arguments

All arguments are scalar doubles (`(1,1) double` in the `arguments` block).

| Argument | Meaning | Default |
|---|---|---|
| `example` | ID of the network topology, see [Network examples](../reference/examples.md). Every node must have exactly three edges (examples 1 to 5); the solver stops with an error otherwise. | required |
| `tau` | Diffusion coefficient. | required |
| `t_end` | Final time. | required |
| `nx_inner` | Number of inner grid cells per edge. Every edge is the interval [0, 1]. | required |
| `nv` | Number of velocity cells on [-8, 8]. They are used to compute the half-range moments of the boundary distributions. | `500` |

!!! warning "example 0"
    The function header states that only `example > 0` is supported and that example 0 has its own solver. Do not call `global_netnondc_hf` with `example = 0`. For example 0, use `ex0_netnondc_hf(tau, t_end, nx_inner, nv)` instead; see [Running the solvers](index.md).

## Fixed settings

The function has no options beyond its arguments. The following values are set inside the code:

| Quantity | Value |
|---|---|
| Robin constant `delta_2` | `2.9155` |
| Sound speed `a` | `sqrt(3)` |
| Grid spacing `dx` | `1/nx_inner`, with one ghost cell at each edge end |
| Time step | `dt = dx`; the number of steps is `round(t_end/dx)` |
| Initial state on every edge | `rho = 1`, `u = 0`, `p = 1` |
| Alpha optimisation | at most 20 sweeps; stops when the maximum change in alpha is below `1e-6` |
| Schwarz iteration per time step | at most 100 iterations; stops when the change is below `1e-12 * max(1, max(abs(z(:))))` |

The discretisation and the parameter optimisation are explained in [Schwarz iteration and Robin parameters](../concepts/domain-decomposition.md).

## Steps of a run

1. Load the network and the boundary states `pB`, `uB`, `rhoB` with `setup_network_topology(example)`.
2. Build linearized kinetic boundary distributions from the macroscopic boundary and initial states. Then compute their half-range moments at each node.
3. Call `couplinghf` to get a constant pressure `pI`, velocity `uI` and coupled density per edge. These values give the Dirichlet values of `z` at the exterior edge ends.
4. Optimise the Robin parameters node by node with `fminsearch`. A line is printed for each sweep.
5. Factorise the system matrix of each edge once (implicit Euler, central differences). Then step in time. In each step the Schwarz iteration solves all edges independently until it converges.
6. Recover the density with `rhoI = (pI - z) / a^2` and save the results.

## Console output

The alpha optimisation prints one line per sweep:

```text
alpha sweep 1: max. nodal spectral radius 1.23e-01, max. change in alpha 4.56e-01
alpha sweep 2: max. nodal spectral radius ...
```

- **max. nodal spectral radius**: the largest spectral radius of the Robin iteration over all nodes after this sweep. Smaller values mean faster Schwarz convergence.
- **max. change in alpha**: the largest change of any Robin parameter compared with the previous sweep. The sweeps stop once this value drops below `1e-6`, and after 20 sweeps at the latest.

The numbers in the example above are placeholders.

The function also prints a warning if, in any time step, the Schwarz iteration ends with a change larger than `1e-8`:

```text
Warning: Schwarz iteration did not converge after 100 iterations (change 3.4e-07).
```

See [Troubleshooting](../troubleshooting.md).

## Output file

The results are saved to a path relative to the current folder:

```text
Data/min_non_hfex<example>t<t_end>tau<tau>nx<nx_inner>nv<nv>.mat
```

For example, `global_netnondc_hf(1, 0.1, 1, 100)` writes `Data/min_non_hfex1t1tau0.1nx100nv500.mat`. Run MATLAB from `src/` so that `Data/` resolves to `src/Data/`; see [Getting started](../getting-started/index.md).

Stored variables:

| Variable | Shape | Content |
|---|---|---|
| `example`, `tau`, `t_end`, `nx_inner`, `nv` | scalar | The input arguments. |
| `rhoI` | `nx × nE` | Density at the final time. |
| `uI` | `nx × nE` | Velocity per edge, constant along the edge. |
| `pI` | `nx × nE` | Pressure per edge, constant along the edge. |
| `z` | `nx × nE` | `p - a^2*rho` at the final time. |
| `rhoB`, `uB`, `pB` | `1 × nE` | Boundary states from `setup_network_topology`. |

Here `nx = nx_inner + 2`: the first and the last row of each column are ghost cells, and rows `2:end-1` are the inner cells. There is one column per edge. All output files are listed in [Output files](../reference/output-files.md).

## Example

```matlab
cd src
global_netnondc_hf(2, 0.1, 1, 100);

S = load("Data/min_non_hfex2t1tau0.1nx100nv500.mat");
plot(S.rhoI(2:end-1, :));        % inner cells, one line per edge
legend("edge " + (1:size(S.rhoI, 2)));
```

The [First run](../getting-started/first-run.md) page walks through a full comparison with the kinetic reference solver.
