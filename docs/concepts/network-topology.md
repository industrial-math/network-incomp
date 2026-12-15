# Network topology

A network in network-incomp is a set of edges joined at nodes. The function `setup_network_topology(example)` describes it with a few arrays, and every solver reads the same description. This page explains those arrays, how edges are oriented, and how boundary states are attached to the open ends of the network.

## Where the description comes from

All three solvers start by calling

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(example);
```

The argument `example` selects one of the built-in networks (0 to 5). Any other value stops with the error `Unknown example. Choose 0, 1, 2, 3, 4 or 5.` The built-in networks are listed in [Network examples](../reference/examples.md). To define your own network, see [Adding a network](../extending/add-network.md).

| Return value | Meaning |
|---|---|
| `nE` | Number of edges |
| `nN` | Number of nodes (junctions) |
| `N` | Cell array with one entry per node, `N{1}` to `N{nN}` |
| `pB`, `uB`, `rhoB` | Boundary states (pressure, velocity, density), one value per edge |

Only junctions count as nodes. The open ends of the network, where boundary data enters, are not nodes and have no entry in `N`.

## Edges

Every edge is the interval [0, 1]. The solvers split it into `nx_inner` cells of width `dx = 1/nx_inner` and add one ghost cell at each end, so each edge has `nx = nx_inner + 2` grid points. The ghost cell at row 1 belongs to the end x = 0, the ghost cell at row `nx` belongs to the end x = 1.

Each edge therefore has a direction: from its end x = 0 to its end x = 1. The solution arrays have one row per grid point and one column per edge, so column `iE` holds the values on edge `iE`. See [Output files](../reference/output-files.md).

## Nodes: the cell array `N`

Each node `N{iN}` has three row vectors of equal length, with one entry per edge attached to the node:

`N{iN}.iE`
:   The indices of the edges attached to node `iN`.

`N{iN}.sign`
:   The orientation of each attached edge relative to the node.
    `+1`: the edge starts at the node, so the node is at the edge end x = 0.
    `-1`: the edge ends at the node, so the node is at the edge end x = 1.

`N{iN}.ad`
:   What lies at the other end of each attached edge.
    `0`: the other end is an exterior end of the network, where the boundary state is prescribed.
    `> 0`: the index of the node at the other end. The edge is an inner edge between two junctions.

Because of this layout, an inner edge appears in exactly two nodes: with `sign = +1` at the node where it starts and `sign = -1` at the node where it ends, and with each node's index in the other's `ad` entry. An edge with an exterior end appears in exactly one node, with `ad = 0`.

!!! note "Edges per node"
    The coupling functions `couplinghf.m` and `couplingm.m` build their equations by the position of an edge within `N{iN}.iE` and handle positions 1, 2 and 3. The macroscopic solvers also store nodal constants in 3 x 3 arrays. The macroscopic solvers therefore require exactly three edges per node and stop with an error otherwise. All built-in networks with more than two edges use exactly three edges per node. Example 0 is the two-edge case and has its own branches in the coupling functions. See [Coupling conditions](coupling-conditions.md).

## Worked example

Example 3 has five edges and two nodes:

```matlab
nE = 5;
nN = 2;

N{1}.iE = [1 2 3];    N{1}.sign = [-1 -1 1];   N{1}.ad = [0 2 0];
N{2}.iE = [2 4 5];    N{2}.sign = [1 -1 1];    N{2}.ad = [1 0 0];

pB = [1 0 2 1 2]; % all except 2
uB = [0 0 0 0 0];
rhoB = [1 0 1 1 1];
```

Reading node 1: edges 1 and 2 end at node 1 (`sign = -1`), edge 3 starts there (`sign = +1`). Edges 1 and 3 have exterior ends (`ad = 0`), and edge 2 leads to node 2 (`ad = 2`). Node 2 lists edge 2 with `sign = +1` and `ad = 1`, which is the matching entry: edge 2 runs from node 2 (x = 0) to node 1 (x = 1).

Arrows in the diagram point from x = 0 to x = 1 on each edge. The boxes `B1` and so on stand for the exterior ends.

```mermaid
graph LR
  B1[exterior end] -- edge 1 --> N1((node 1))
  N2((node 2)) -- edge 2 --> N1
  N1 -- edge 3 --> B3[exterior end]
  B4[exterior end] -- edge 4 --> N2
  N2 -- edge 5 --> B5[exterior end]
```

## Boundary states `pB`, `uB`, `rhoB`

The vectors `pB`, `uB` and `rhoB` have one entry per edge, but only the entries of edges with an exterior end are used. The entries of inner edges are placeholders, which is why the comments in `setup_network_topology.m` say, for example, "only 1st and last value required".

The solvers assign the boundary state to the exterior end of each such edge, depending on its orientation:

| Edge with `ad = 0` | Node at | Exterior end at | Value used there |
|---|---|---|---|
| `sign = +1` | x = 0 | x = 1 | `pB`, `uB`, `rhoB` of the edge |
| `sign = -1` | x = 1 | x = 0 | `pB`, `uB`, `rhoB` of the edge |

All other edge ends, and the interior of every edge, start from the same initial state: density 1, velocity 0 and pressure 1 on every edge (`rho0`, `u0`, `p0` in the solvers).

In example 3, this gives pressure 1 at the exterior ends of edges 1 and 4 (both at x = 0) and pressure 2 at the exterior ends of edges 3 and 5 (both at x = 1). Edge 2 is inner, so its entries are not used.

### From macroscopic states to kinetic data

The solvers turn each macroscopic state (rho, u, p) into a linearised kinetic distribution on the velocity grid,

```matlab
(rho + v.*u + 0.5*(v.^2 - 1).*(p - rho)) .* M
```

with the Maxwellian `M = exp(-v.^2/2)/sqrt(2*pi)`. Half-range velocity moments of these distributions, taken over the velocities that enter the node, are the data `g` passed to the coupling functions. The orientation decides which half is used: velocities v > 0 of the x = 0 boundary distribution for edges with `sign = -1`, and velocities v < 0 of the x = 1 boundary distribution for edges with `sign = +1`. The coupling itself is described in [Coupling conditions](coupling-conditions.md).

In the macroscopic solvers, the exterior ends also receive fixed Dirichlet values for z = p - a^2 rho, while the node-attached ends receive Robin transmission conditions. See [Schwarz iteration and Robin parameters](domain-decomposition.md).
