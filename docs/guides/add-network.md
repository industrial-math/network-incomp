# Adding a network example

This guide shows how to add a new network topology to `scr/setup_network_topology.m` so that the solvers can use it. It also lists the constraints on a new network that follow from the coupling functions and solvers.

All solvers get their network from one call, `setup_network_topology(example)`. To add a network, you add an `elseif` branch for a new example ID to this function. No other file needs to change, as long as the network meets the constraints below.

## Constraints on the network

Check these constraints before you design a network. The code does not check them, so a network that breaks them fails with an indexing error or gives a wrong or singular system.

| Constraint | Where it comes from |
|---|---|
| Every node has exactly three attached edges. | `couplinghf` and `couplingm` build the node equations with `switch ie` over `case 1`, `case 2` and `case 3` only. The macroscopic solvers allocate `Cij = zeros(3, 3, nN)`. In the kinetic solver, `C3` is a 3 x 3 matrix. |
| The new example ID is not `0`. | `couplinghf`, `couplingm` and `kinetic_net_non` treat `example == 0` as a special case with a hard-coded two-edge system and full transmission. Every other ID uses the general junction code. |
| `pB`, `uB` and `rhoB` are row vectors of length `nE`. | The solvers index them per edge (`rhoB(IE)`) and transpose them to build one boundary distribution per edge. |

**Why each node needs exactly three edges.** Both coupling functions preallocate a square system: `4*nE` unknowns in `couplinghf` and `3*nE` in `couplingm`. The system is filled as follows:

- three node equations per node;
- boundary equations for each exterior edge: three in `couplinghf`, two in `couplingm`;
- dummy equations for each inner edge: two in `couplinghf`, one in `couplingm`.

The number of equations equals the number of unknowns only when every node has three edges. Fewer edges leave rows of the system empty. More than three edges are not handled by the `switch` over `ie` or by the 3 x 3 arrays.

**Kinetic node coupling.** In `kinetic_net_non`, every example other than `0` uses

```matlab
C3 = (ones(3) - eye(3)) / 2;
```

The distribution leaving a node into an edge is half the sum of the distributions arriving from the other two edges. This equal split is built into the code for all examples other than `0`.

!!! note
    The macroscopic solvers `global_netnondc_hf` and `global_netnondc_m` support only `example > 0`. A new junction network with an ID of 1 or higher is used by all three solvers.

## How a network is described

`setup_network_topology` returns `[nE, nN, N, pB, uB, rhoB]`:

`nE`
:   Number of edges. Every edge is the interval [0, 1].

`nN`
:   Number of nodes (junctions).

`N`
:   Cell array with one struct per node. `N{iN}` has three fields, each a row vector with one entry per attached edge:

    - `iE`: the indices of the edges attached to node `iN`.
    - `sign`: `+1` if the edge starts at the node (its end x = 0 is at the node), `-1` if the edge ends at the node (its end x = 1 is at the node).
    - `ad`: `0` if the edge is an exterior edge, otherwise the index of the node at the other end of the edge.

`pB`, `uB`, `rhoB`
:   Pressure, velocity and density imposed at the free end of each exterior edge.

An inner edge connects two nodes, so it appears in two node structs. An exterior edge appears in exactly one node struct. Its other end is a boundary of the network.

## Step 1: Draw and number the network

Draw the network. Then decide on the following:

1. Number the edges `1` to `nE` and the nodes `1` to `nN`.
2. For every edge, choose an orientation: the node where it starts (x = 0) and the node where it ends (x = 1).
3. For an exterior edge, choose whether the node is at x = 0 (the free end is at x = 1) or at x = 1 (the free end is at x = 0).

This guide uses a network with three nodes, three inner edges that form a triangle, and three exterior edges:

```mermaid
graph LR
    B1(( )) -- "edge 1" --> N1((node 1))
    N1 -- "edge 2" --> N2((node 2))
    N2 -- "edge 3" --> N3((node 3))
    N1 -- "edge 4" --> N3
    N2 -- "edge 5" --> B5(( ))
    N3 -- "edge 6" --> B6(( ))
```

Each arrow points from x = 0 to x = 1. Every node has three edges, so the network meets the constraints. The built-in examples 2, 4 and 5 also contain cycles.

## Step 2: Add the branch

Open `scr/setup_network_topology.m`. Add a new branch before the final `else`, using the next free ID. Example 5 is the last built-in example, so the new ID is 6:

```matlab
elseif (example == 6)
    nE = 6;
    nN = 3;

    N{1}.iE = [1 2 4];    N{1}.sign = [-1 1 1];    N{1}.ad = [0 2 3];
    N{2}.iE = [2 3 5];    N{2}.sign = [-1 1 1];    N{2}.ad = [1 3 0];
    N{3}.iE = [3 4 6];    N{3}.sign = [-1 -1 1];   N{3}.ad = [2 1 0];

    pB = [1 0 0 0 2 2];   % only exterior edges 1, 5 and 6 are used
    uB = [0 0 0 0 0 0];
    rhoB = [1 0 0 0 1 1];
```

## Step 3: Make both ends of every inner edge agree

An inner edge appears at two nodes. The two entries must match:

- At one node the edge has `sign` `+1`, at the other node it has `sign` `-1`.
- At node `i`, `ad` holds the other node `j`. At node `j`, `ad` holds `i`.

For edge 2 in the example:

| Node | `iE` entry | `sign` | `ad` |
|---|---|---|---|
| 1 | 2 | `+1` (starts here) | 2 |
| 2 | 2 | `-1` (ends here) | 1 |

The coupling functions add the dummy equations of an inner edge only at the node where `ad > iN`, which is the end with the smaller node index. If `ad` is wrong at either end, the dummy equations are added too often or not at all, and the linear system no longer matches the network.

An exterior edge has `ad = 0` and its `sign` tells the solvers which end is free:

- `sign = -1`: the edge ends at the node, so the boundary values are imposed at x = 0. Edge 1 in the example is set up this way.
- `sign = +1`: the edge starts at the node, so the boundary values are imposed at x = 1. Edges 5 and 6 are set up this way.

## Step 4: Set the boundary data

All edges start from the same state: `rho = 1`, `u = 0`, `p = 1`. The solvers then replace the free end of each exterior edge with `rhoB`, `uB` and `pB` from your branch. Inner edges use the initial state at both ends, so their entries in `pB`, `uB` and `rhoB` are not used. The built-in examples set these entries to `0`.

Give `pB`, `uB` and `rhoB` exactly `nE` entries each, as row vectors.

## Step 5: Update the error message

The final `else` lists the valid IDs. Add the new one:

```matlab
else
    error('Unknown example. Choose 0, 1, 2, 3, 4, 5 or 6.');
end
```

## Step 6: Check the new network

The code does not validate a topology. To check the constraints above, run the following snippet in MATLAB from `scr/`. It is not part of the repository.

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(6);
count = zeros(1, nE);
for iN = 1:nN
    assert(numel(N{iN}.iE) == 3, 'Node %d does not have three edges.', iN);
    for ie = 1:3
        IE = N{iN}.iE(ie);
        aD = N{iN}.ad(ie);
        count(IE) = count(IE) + 1;
        if aD > 0
            k = find(N{aD}.iE == IE);
            assert(isscalar(k), 'Edge %d is not attached to node %d.', IE, aD);
            assert(N{aD}.ad(k) == iN, 'ad of edge %d does not match at nodes %d and %d.', IE, iN, aD);
            assert(N{aD}.sign(k) == -N{iN}.sign(ie), 'sign of edge %d does not flip between nodes %d and %d.', IE, iN, aD);
        end
    end
end
assert(all(count >= 1 & count <= 2), 'Every edge must be attached to one or two nodes.');
assert(isequal(size(pB), [1 nE]) && isequal(size(uB), [1 nE]) && isequal(size(rhoB), [1 nE]), ...
       'pB, uB and rhoB must be 1 x nE row vectors.');
```

If the checks pass, run the macroscopic solvers on a coarse grid. The argument values below are only examples for a short test run:

```matlab
global_netnondc_hf(6, 1, 0.1, 50);
global_netnondc_m(6, 1, 0.1, 50);
```

Watch the console output of the alpha sweeps and look for the warning `Schwarz iteration did not converge`. A singular or badly scaled coupling system usually shows up as a MATLAB warning from `linsolve` or `\` during the coupling step.

The kinetic reference `kinetic_net_non(6, epsilon, tau, t_end, nx_inner)` also works with the new ID. It is slow for small `epsilon`, so use a moderate value for a first check. See [kinetic_net_non](../reference/kinetic-net-non.md).

## See also

- [Networks, edges and nodes](../concepts/network-topology.md) describes the built-in examples 0 to 5.
- [Junction coupling conditions](../concepts/coupling-conditions.md) explains the linear systems in `couplinghf` and `couplingm`.
- [setup_network_topology](../reference/setup-network-topology.md) is the function reference.
