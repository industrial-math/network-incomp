# Adding a network example

Networks are not read from files. Each one is a hard-coded `example` branch in `scr/setup_network_topology.m`. This page shows how to add a branch and which rules the coupling routines and solvers place on the network.

## How a network example is used

All three solvers start with the same call:

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(example);
```

The integer `example` selects a branch in an `if`/`elseif` chain. If no branch matches, the function raises an error:

```text
Unknown example. Choose 0, 1, 2, 3, 4 or 5.
```

A new network therefore needs a new `elseif (example == ...)` branch placed before the final `else`. The branch sets the six return values. The solvers never see the `example` number directly, with two exceptions where `example == 0` has its own code path (see [Constraints](#constraints-from-the-code) below). The number also appears in the output file names (see [Output files](../reference/output-files.md)).

For the meaning of each field, see [Network representation](../concepts/network-topology.md). The existing networks are listed in [Network examples](../reference/network-examples.md).

## Steps

### 1. Choose an example number

Pick an unused number greater than 0, for example `6`. Do not reuse `0`. `couplinghf`, `couplingm` and `kinetic_net_non` treat `example == 0` as a fixed two-edge network and ignore the topology you set.

### 2. Number and orient the edges

Every edge is the interval [0, 1]. Number the edges `1` to `nE` and give each edge a direction from x = 0 to x = 1. The direction determines the sign that the edge gets at each node it touches:

| Edge end at the node | `sign` |
|---|---|
| The edge starts at the node (x = 0) | `1` |
| The edge ends at the node (x = 1) | `-1` |

The two kinds of edges are attached differently:

- An **inner edge** connects two nodes. It must appear at both of them, with `sign = 1` at the node where it starts and `sign = -1` at the node where it ends.
- An **exterior edge** is attached to one node only. Its other end is a free boundary of the network.

### 3. Fill in `nE`, `nN` and `N`

`N` is a cell array with one struct per node. All three fields are row vectors with one entry per attached edge, in the same order:

`N{iN}.iE`
:   Indices of the edges attached to node `iN`.

`N{iN}.sign`
:   `1` or `-1` for each edge, as described in step 2.

`N{iN}.ad`
:   `0` for an exterior edge. For an inner edge, the index of the node at the other end of that edge.

The `ad` entries must match on both sides. If edge `e` runs from node `i` to node `j`, then edge `e` appears in `N{i}` with `ad = j` and in `N{j}` with `ad = i`. The coupling routines add one extra equation per inner edge. They do this only at the node whose index is smaller than the `ad` value (`if aD > iN`), so a wrong `ad` value changes the linear system.

### 4. Set the boundary values `pB`, `uB`, `rhoB`

Each of `pB`, `uB` and `rhoB` is a row vector of length `nE`. The solvers build a linearized Maxwellian from these values and impose it at the free end of each exterior edge:

- At x = 1 for an exterior edge with `sign = 1`.
- At x = 0 for an exterior edge with `sign = -1`.

Ends attached to a node use the solvers' fixed initial state (`rho = 1`, `u = 0`, `p = 1`) instead. As a result, the entries for inner edges are never used. The existing examples set them to `0`, with comments such as `% only 1st and last value required`.

!!! note
    The initial state `rho0 = 1`, `u0 = 0`, `p0 = 1` on every edge is set inside the solvers, not in `setup_network_topology`. A network example only controls the topology and the boundary values.

### 5. Update the error message

The final `else` branch lists the valid numbers in its message. Add your new number so that the message stays correct:

```matlab
else
    error('Unknown example. Choose 0, 1, 2, 3, 4, 5 or 6.');
end
```

## Constraints from the code

### Every node must have exactly three edges (for example > 0)

The macroscopic coupling routines are written for junctions of three edges. The solver headers state this too: "Only example > 0 is supported (junctions of three edges)". The code enforces it in several places:

- In `couplinghf` and `couplingm`, each node contributes three rows to the linear system. The node equations are written for edge positions `ie = 1`, `2` and `3` (a `switch ie` with exactly these cases). A fourth edge at a node gets no node equations.
- The number of equations matches the number of unknowns only when every node has three attached edge ends:

    | Routine | Unknowns | Equations |
    |---|---|---|
    | `couplinghf` | 4 · `nE` | 3 · `nN` + 3 · (exterior edges) + 2 · (inner edges) |
    | `couplingm` | 3 · `nE` | 3 · `nN` + 2 · (exterior edges) + 1 · (inner edges) |

    Both counts are equal exactly when 3 · `nN` = 2 · (inner edges) + (exterior edges), which means three edge ends per node.

- `global_netnondc_hf` and `global_netnondc_m` store nodal constants in a `3 × 3 × nN` array and assign a matrix built from the node's edges into it. That assignment requires three edges per node.

A useful check for a new example is `3 * nN == 2 * n_inner + n_exterior`.

### Kinetic transmission matrix

`kinetic_net_non` distributes the outgoing distributions at each node with a matrix `C3`:

```matlab
if example == 0
    C3 = ones(2) - eye(2);         % two edges, full transmission
else
    C3 = (ones(3) - eye(3)) / 2;   % three edges, equal split
end
```

For every `example` other than 0, the solver uses the three-edge equal split at every node. It indexes `C3(1:num_edges, 1:num_edges)`, so a node with more than three edges is not supported. A node with two edges would get the truncated three-edge matrix, not full transmission. `kinetic_net_non` also calls `couplinghf` to build its well-prepared initial condition, so the three-edge rule above applies to the kinetic solver as well.

### Example 0 is special

`couplinghf` and `couplingm` use a hard-coded 8 × 8 system for `example == 0`. The macroscopic solvers do not support example 0 at all. A new two-edge network cannot reuse this path under another number.

## Worked illustration

The following branch describes a chain of three junctions. It is an illustration of the rules above. It is not part of the repository and has not been checked against reference results.

```mermaid
graph LR
    B1((free)) -- "e1" --> N1((node 1))
    N1 -- "e2" --> B2((free))
    N1 -- "e3" --> N2((node 2))
    N2 -- "e4" --> B4((free))
    N2 -- "e5" --> N3((node 3))
    N3 -- "e6" --> B6((free))
    N3 -- "e7" --> B7((free))
```

The arrows point from x = 0 to x = 1. Edges 3 and 5 are inner edges. All other edges are exterior. The count check holds: 3 · 3 = 2 · 2 + 5.

```matlab
elseif (example == 6)
    nE = 7;
    nN = 3;

    N{1}.iE = [1 2 3];    N{1}.sign = [-1 1 1];    N{1}.ad = [0 0 2];
    N{2}.iE = [3 4 5];    N{2}.sign = [-1 1 1];    N{2}.ad = [1 0 3];
    N{3}.iE = [5 6 7];    N{3}.sign = [-1 1 1];    N{3}.ad = [2 0 0];

    pB = [1 2 0 2 0 2 2]; % entries 3 and 5 (inner edges) are not used
    uB = [0 0 0 0 0 0 0];
    rhoB = [1 1 0 1 0 1 1];
```

Edge 1 has `sign = -1` and `ad = 0`, so its free end is at x = 0, and `pB(1)`, `uB(1)` and `rhoB(1)` are imposed there. Edges 2, 4, 6 and 7 have `sign = 1`, so their boundary values are imposed at x = 1.

## Checking a new example

Work from the `scr/` folder so that results can be written to `Data/` (see [Getting started](../getting-started/index.md)). First check the returned topology:

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(6);
```

Then run a solver with the new number, for example:

```matlab
global_netnondc_hf(6, tau, t_end, nx_inner)
```

The function arguments are described in [Function reference](../reference/functions.md). If the Schwarz iteration warns that it did not converge, see [Troubleshooting](../troubleshooting.md).
