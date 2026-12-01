# Network representation

A network in network-incomp is a set of edges joined at nodes. The function `setup_network_topology` describes it as an edge count, a node count, a per-node list of attached edges, and boundary states for the free edge ends. All three solvers and both coupling functions read the network from this description.

## Where the network comes from

Each solver begins by calling

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(example);
```

The integer `example` selects one of the hard-coded networks in `scr/setup_network_topology.m`. Examples 0 to 5 are defined. Any other value stops with the error `Unknown example. Choose 0, 1, 2, 3, 4 or 5.`. The individual networks are listed in [Network examples](../reference/network-examples.md).

| Output | Meaning |
|---|---|
| `nE` | Number of edges |
| `nN` | Number of nodes (junctions) |
| `N` | Cell array with one struct per node, `N{1}` to `N{nN}` |
| `pB` | Boundary pressure, one value per edge |
| `uB` | Boundary velocity, one value per edge |
| `rhoB` | Boundary density, one value per edge |

## Edges

Every edge is the interval [0, 1]. The solvers set `x_L = 0` and `x_R = 1` and divide each edge into `nx_inner` cells of width `dx = 1/nx_inner`. They also add one ghost cell at each end, so every edge has `nx_inner + 2` cells.

Edges are identified by their index 1 to `nE`. In the solution arrays, the edge index is the column. For example, `rhoI(:, 3)` is the density on edge 3, and `f(:, :, 3)` is the kinetic distribution on edge 3.

Each edge has an orientation that runs from x = 0 to x = 1. The orientation defines which end of the edge touches a given node.

## Nodes: the cell array `N`

Each entry `N{iN}` describes node `iN` with three row vectors of equal length. The position `ie` in these vectors refers to the same attached edge in all three.

`N{iN}.iE`
:   Indices of the edges attached to node `iN`.

`N{iN}.sign`
:   Orientation of each attached edge relative to the node:

    - `+1`: the edge starts at the node, so its x = 0 end touches the node.
    - `-1`: the edge ends at the node, so its x = 1 end touches the node.

    The comment in `setup_network_topology.m` calls these "outgoing" (`1`) and "ingoing" (`-1`).

`N{iN}.ad`
:   What lies at the other end of each attached edge:

    - `0`: the edge is an exterior (boundary) edge. Its other end is a free end of the network, where a boundary state is prescribed.
    - a positive value: the edge is an inner edge, and the value is the index of the node at its other end.

For example, example 2 contains:

```matlab
N{1}.iE = [1 2 3];    N{1}.sign = [-1 1 1];    N{1}.ad = [0 2 3];
N{2}.iE = [2 4 5];    N{2}.sign = [-1 1 1];    N{2}.ad = [1 3 4];
```

These lines mean the following:

- Edge 1 ends at node 1. It is exterior, so its x = 0 end is a free end.
- Edge 2 starts at node 1 and ends at node 2. Node 1 records `ad = 2` for it, and node 2 records `ad = 1`.
- Edge 3 starts at node 1 and leads to node 3.

In all shipped examples, the entries follow two patterns:

- An inner edge appears in exactly two nodes, with `sign = +1` at one and `sign = -1` at the other. Each of those nodes points to the other through `ad`.
- An exterior edge appears in exactly one node.

## A worked example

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

In the diagram below, arrows point from x = 0 to x = 1 on each edge:

```mermaid
graph LR
    B1(( )) -- "edge 1" --> N1((node 1))
    N2((node 2)) -- "edge 2" --> N1
    N1 -- "edge 3" --> B3(( ))
    B4(( )) -- "edge 4" --> N2
    N2 -- "edge 5" --> B5(( ))
```

Edge 2 is the only inner edge. It starts at node 2 (`sign = 1`, `ad = 1`) and ends at node 1 (`sign = -1`, `ad = 2`). Edges 1, 3, 4 and 5 are exterior, and each has one free end.

## Boundary states `pB`, `uB`, `rhoB`

The boundary vectors have one entry per edge. They give the pressure, velocity and density imposed at the free end of an exterior edge. Which end is free depends on the edge's sign at its node:

| Edge at its node | Node end | Free end with `pB`, `uB`, `rhoB` |
|---|---|---|
| `sign = +1` | x = 0 | x = 1 |
| `sign = -1` | x = 1 | x = 0 |

The solvers convert these macroscopic values into linearized Maxwellian boundary distributions on the velocity grid:

```matlab
(rho + v.*u + 0.5*(v.^2 - 1).*(p - rho)) .* M
```

Here `M` is the standard Maxwellian. From these distributions, the solvers compute the half-range moments that enter the [macroscopic coupling conditions](coupling-conditions.md). The kinetic solver also uses them directly as inflow data, as described in [Kinetic BGK model and node coupling](kinetic-model.md).

!!! note "Entries for inner edges are not used"
    The solvers overwrite the boundary values of inner edges with the initial state (`rho = 1`, `u = 0`, `p = 1`). The entries of `pB`, `uB` and `rhoB` for inner edges are therefore placeholders. The code comments state this, for example "only 1st and last value required" in examples 2 and 5, and "all except 2" in example 3.

## Constraints on the description

Some limits follow from how the coupling functions and solvers use `N`:

- **Three edges per node at most for macroscopic coupling.** `couplinghf` and `couplingm` handle attached edges in positions 1, 2 and 3 of `N{iN}.iE`. The macroscopic solvers allocate their nodal constants as 3-by-3 arrays. The position of an edge within `N{iN}.iE` determines which rows of the coupling system it fills.
- **Example 0 is special.** It is a single node joining two edges. The coupling functions solve it with a separate, hard-coded system. The macroscopic solvers `global_netnondc_hf` and `global_netnondc_m` support only `example > 0`.
- **Fixed kinetic transmission at nodes.** `kinetic_net_non` uses full transmission between two edges for example 0. For every other example, it uses an equal split among three edges.

See [Adding a network example](../usage/custom-networks.md) for how to add a new network within these limits.
