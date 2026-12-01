# Junction coupling conditions

The macroscopic solvers need a pressure, a velocity and a density on every edge before they start. These values come from the kinetic coupling conditions at the nodes. network-incomp has two ways to turn the kinetic conditions into macroscopic ones: `couplinghf` and `couplingm`. Both build and solve one global linear system for the whole network.

## Why a coupling step is needed

On each edge, the macroscopic solvers solve a convection-diffusion equation with a **constant pressure and velocity per edge** (see [Macroscopic limit and Schwarz iteration](macroscopic-limit.md)). Those constants, and the density used for the Dirichlet values at the exterior edge ends, are not prescribed directly. They are determined by:

- the kinetic boundary data at the exterior edge ends, reduced to half-range velocity moments, and
- conditions at every node that link the edges meeting there.

Both coupling functions take this data and return one value of pressure `S`, velocity `q` and density `rho` per edge:

```matlab
[S, q, rho] = couplinghf(example, g, nE, nN, N)
[S, q, rho] = couplingm(example, g, nE, nN, N)
```

`nE`, `nN` and `N` describe the network as returned by `setup_network_topology` (see [Networks, edges and nodes](network-topology.md)). `g` holds the half-range moments, one column per edge.

## Input data: half-range moments

The solvers build linearized kinetic boundary distributions from the macroscopic boundary states (see [Kinetic BGK model and reference solver](kinetic-model.md)) and integrate them over half of the velocity grid. For each edge attached to a node:

| Edge orientation at the node | Distribution | Velocities integrated over |
|---|---|---|
| Edge ends at the node (`sign = -1`, x = 1) | `BC_L` | v > 0 |
| Edge starts at the node (`sign = +1`, x = 0) | `BC_R` | v < 0 |

Three moments are computed this way:

| Variable | Moment |
|---|---|
| `rho1` | 0th half-range moment, sum of f · dv |
| `u1` | 1st half-range moment, sum of v f · dv |
| `p1` | 2nd half-range moment, sum of v² f · dv |

The moments are computed for every edge, but the coupling functions only read the column of `g` for edges with an exterior end (`ad = 0`).

## The two approaches compared

| | `couplinghf` | `couplingm` |
|---|---|---|
| Description in the code | Half-moment approximation and kinetic coupling conditions | Maxwellian node conditions |
| Moments used (`g`) | `[rho1; u1; p1]`, 3 × nE | `[u1; p1]`, 2 × nE |
| Unknowns per edge | 4 (`S`, `q`, `rho` and one further unknown that is not returned) | 3 (`S`, `q`, `rho`) |
| Size of the system | 4·nE × 4·nE | 3·nE × 3·nE |
| `del1` for junction examples (1–5) | `0.528767` | `4/(3*sqrt(2*pi))` |
| Equations per exterior edge end | 3 | 2 |
| Dummy equations per inner edge | 2 | 1 |
| Linear solver for junction examples | `A \ b` | `linsolve(A, b)` |
| Example 0 | Separate hard-coded 8 × 8 system | Same hard-coded 8 × 8 system |

## Structure of the linear system (examples 1–5)

For the junction examples, both functions assemble the system in the same way. The unknown vector `m` is split into blocks of length `nE`:

| Block of `m` | Meaning | Returned as |
|---|---|---|
| `m(1:nE)` | pressure per edge | `S` |
| `m(nE+1:2*nE)` | velocity per edge | `q` |
| `m(2*nE+1:3*nE)` | density per edge | `rho` |
| `m(3*nE+1:4*nE)` | further unknown per edge (`couplinghf` only) | not returned |

The rows of `A` fall into three groups.

```mermaid
flowchart TB
    A["Rows 1 to 3*nN: three node equations per node"]
    B["Next rows: boundary equations per exterior edge end<br/>(3 in couplinghf, 2 in couplingm), right-hand side from g"]
    C["Last rows: dummy equations for inner edges<br/>(2 in couplinghf, 1 in couplingm), right-hand side 0"]
    A --> B --> C
```

### Node equations

Every node contributes three rows. For the edges 1, 2, 3 attached to a node (in the order of `N{iN}.iE`) with orientations s₁, s₂, s₃ (`N{iN}.sign`), the entries set in the code give:

1. s₁ q₁ + s₂ q₂ + s₃ q₃ = 0
2. S₁ + del1 · s₁ q₁ − S₂ − del1 · s₂ q₂ = 0
3. S₂ + del1 · s₂ q₂ − S₃ − del1 · s₃ q₃ = 0

The first row is a balance of the velocities over the node. The other two rows make S + del1 · s q equal on all three edges. The two functions use the same node equations and differ only in the value of `del1`.

!!! note
    The code fills these rows with a `switch` over the position of the edge at the node, with cases 1, 2 and 3. Nodes with more than three edges are not handled. See [Adding a network example](../guides/add-network.md).

### Boundary equations at exterior edge ends

Each edge end with `ad = 0` adds rows whose right-hand side is the column `g(:, IE)` of that edge. The rows are numbered consecutively in the order in which the exterior ends are found while looping over the nodes.

In `couplinghf` the code uses the constants

```matlab
alpha  = (5*pi - 16) / (sqrt(2*pi) * (pi - 3));
beta   = (3*pi - 10) / (pi - 3);
gamma  = (3*pi - 8) / (sqrt(2*pi) * (pi - 3));
lambda = sqrt(alpha + 2*gamma) / (nthroot(2*pi, 4) * alpha);
```

With s the orientation of the edge at the node and w the fourth unknown, the three equations per exterior end are:

| Right-hand side | Equation in `couplinghf` |
|---|---|
| `rho1` | −s/√(2π) · q + 1/2 · rho + ((γβ − α)/(αγ) − λ)/2 · w |
| `u1` | −s/(2√(2π)) · S + 1/2 · q − s/(2√(2π)) · rho − s/2 · w |
| `p1` | 1/2 · S − 2s/√(2π) · q − λα/(2γ) · w |

`couplingm` has two equations per exterior end. They are the last two rows above without the term in w:

| Right-hand side | Equation in `couplingm` |
|---|---|
| `u1` | −s/(2√(2π)) · S + 1/2 · q − s/(2√(2π)) · rho |
| `p1` | 1/2 · S − 2s/√(2π) · q |

### Dummy equations for inner edges

An inner edge connects two nodes. The node equations already couple it on both sides, so it contributes no boundary equations. To get a square, regular system, the code adds equations with right-hand side 0 at the end of `A`. Each inner edge is handled once, at the node whose index is smaller than the value in `ad`:

- `couplinghf`: two rows that set `rho` and the fourth unknown of the edge to 0.
- `couplingm`: one row that sets `rho` of the edge to 0. The code comment calls it a "dummy equation for regularity reason".

### Counting equations

The number of rows matches the number of unknowns for the built-in junction examples. For example 2 (nN = 4, nE = 7, two exterior ends, five inner edges):

| | Node rows | Boundary rows | Dummy rows | Total | Unknowns |
|---|---|---|---|---|---|
| `couplinghf` | 3 · 4 = 12 | 3 · 2 = 6 | 2 · 5 = 10 | 28 | 4 · 7 = 28 |
| `couplingm` | 3 · 4 = 12 | 2 · 2 = 4 | 1 · 5 = 5 | 21 | 3 · 7 = 21 |

## Example 0: the hard-coded system

Example 0 is a single node with two edges that both start there (`sign = [1 1]`, both ends exterior). It is not assembled by the loops above. Both `couplinghf` and `couplingm` contain the same explicit 8 × 8 matrix for this case, with `del1 = 4/sqrt(2*pi)`. The unknowns are ordered `[S1 S2 q1 q2 rho1 rho2 w1 w2]`:

- Rows 1–3 and 4–6 are the three `couplinghf`-type boundary equations (with s = +1) for edge 1 and edge 2. Their right-hand sides are `g(:,1)` and `g(:,2)`.
- Row 7 is q₁ + q₂ = 0.
- Row 8 is S₁ − S₂ + del1 · (q₁ + q₂) = 0. Together with row 7 this gives S₁ = S₂.

The system is solved with `linsolve`. Because rows 1–6 read three entries from each column of `g`, this case expects `g` with three rows, also in `couplingm`.

## Which solver uses which coupling

| Solver | Coupling function | `g` | Outputs used |
|---|---|---|---|
| [`kinetic_net_non`](../reference/kinetic-net-non.md) | `couplinghf` | `[rho1; u1; p1]` | `S` and `q`, for the well-prepared initial distribution |
| [`global_netnondc_hf`](../reference/global-netnondc-hf.md) | `couplinghf` | `[rho1; u1; p1]` | `S` and `q` as constant `pI`, `uI` per edge; `rho` for the Dirichlet value z = p − a²·rho at exterior ends |
| [`global_netnondc_m`](../reference/global-netnondc-m.md) | `couplingm` | `[u1; p1]` | as in `global_netnondc_hf` |

The kinetic reference solver always uses `couplinghf`, also for example 0. The two macroscopic solvers support only examples greater than 0. They also differ in the constant `delta_2` of the Robin transmission conditions. See [Macroscopic limit and Schwarz iteration](macroscopic-limit.md).

For the exact function signatures and input validation, see [couplinghf and couplingm](../reference/coupling-functions.md).
