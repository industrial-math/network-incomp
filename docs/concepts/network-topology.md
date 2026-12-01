# Networks, edges and nodes

A network in network-incomp is a set of edges joined at nodes. `setup_network_topology(example)` builds it from a numeric example ID, together with the macroscopic boundary data at the open edge ends. This page explains how that description works and lists the six built-in networks.

## How a network is described

Every solver begins with the same call:

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(example);
```

`nE`
:   Number of edges. Every edge is the interval [0, 1]. The solvers set `x_L = 0` and `x_R = 1` and divide each edge into `nx_inner` cells, with one ghost cell at each end.

`nN`
:   Number of nodes (junctions).

`N`
:   A cell array with one struct per node. `N{iN}` describes node `iN`.

`pB`, `uB`, `rhoB`
:   Row vectors of length `nE` with the pressure, velocity and density at the exterior edge ends. See [Boundary data](#boundary-data).

### The node structs

Each `N{iN}` has three fields. All three are row vectors with one entry per attached edge, in the same order.

| Field | Meaning |
|---|---|
| `N{iN}.iE` | Indices of the edges attached to node `iN`. |
| `N{iN}.sign` | `+1` if the edge starts at the node (its end `x = 0` is at the node). `-1` if the edge ends at the node (its end `x = 1` is at the node). |
| `N{iN}.ad` | `0` if the edge is exterior, meaning its other end is an open end of the network with boundary data. A positive value marks an inner edge. In the built-in examples, this value is the index of the node at the other end of the edge. |

The code comment in `setup_network_topology.m` also describes `sign` as "1 outgoing; -1 ingoing". The orientation therefore gives each edge a direction from `x = 0` to `x = 1`.

An inner edge appears in two node structs. At its start node it has `sign = +1`, and at its end node it has `sign = -1`. In each struct, `ad` points to the other node. An exterior edge appears in only one node struct, and there it has `ad = 0`.

For example, network 2 is defined like this:

```matlab
N{1}.iE = [1 2 3];    N{1}.sign = [-1 1 1];    N{1}.ad = [0 2 3];
N{2}.iE = [2 4 5];    N{2}.sign = [-1 1 1];    N{2}.ad = [1 3 4];
N{3}.iE = [3 4 6];    N{3}.sign = [-1 -1 1];   N{3}.ad = [1 2 4];
N{4}.iE = [5 6 7];    N{4}.sign = [-1 -1 1];   N{4}.ad = [2 3 0];
```

Edge 2 starts at node 1 (`sign = 1`, `ad = 2`) and ends at node 2 (`sign = -1`, `ad = 1`). Edge 1 ends at node 1 and has `ad = 0`, so its end `x = 0` is an open end of the network.

!!! note
    In examples 1 to 5, every node has exactly three attached edges. Example 0 has one node with two edges. The macroscopic solvers and the coupling functions only handle examples greater than 0 with up to three edges per node. See [Junction coupling conditions](coupling-conditions.md) and [Macroscopic limit and Schwarz iteration](macroscopic-limit.md).

## Initial state

All solvers start every edge from the same macroscopic state:

```matlab
p0   = ones(1, nE);
u0   = zeros(1, nE);
rho0 = ones(1, nE);
```

So the initial state on every edge is ρ = 1, u = 0, p = 1. The state is used in two ways:

- **Boundary data at inner edge ends.** Edge ends at a node take this state as their boundary data, as described in the next section.
- **Initial density in the macroscopic solvers.** It gives the initial density in the inner cells.

The kinetic solver builds a well-prepared initial distribution from the boundary data and the coupled state. See [Kinetic BGK model and reference solver](kinetic-model.md).

## Boundary data

`pB`, `uB` and `rhoB` hold one value per edge. Only the entries of exterior edges are used. The solvers decide which edge end receives which state with the following loop, which is the same in all three solvers:

```matlab
rho_bc_L_mac = rho0; u_bc_L_mac = u0; p_bc_L_mac = p0;
rho_bc_R_mac = rhoB; u_bc_R_mac = uB; p_bc_R_mac = pB;

for iN = 1:nN
    for ie = 1:length(N{iN}.iE)
        IE = N{iN}.iE(ie);
        aD = N{iN}.ad(ie);
        if N{iN}.sign(ie) < 0
            rho_bc_R_mac(IE) = rho0(IE);   % end x = 1 at the node: initial state
            ...
            if aD <= 0
                rho_bc_L_mac(IE) = rhoB(IE);   % exterior end x = 0: boundary data
                ...
            end
        end
    end
end
```

The loop has the following effect for each kind of edge:

| Edge | State at `x = 0` | State at `x = 1` |
|---|---|---|
| Exterior, starts at a node (`sign = +1`, `ad = 0`) | initial state | `pB`, `uB`, `rhoB` |
| Exterior, ends at a node (`sign = -1`, `ad = 0`) | `pB`, `uB`, `rhoB` | initial state |
| Inner edge | initial state | initial state |

The boundary data are therefore applied at the open end of each exterior edge. For inner edges, the entries in `pB`, `uB` and `rhoB` are overwritten and play no role. The built-in examples set them to 0.

The solvers convert each macroscopic state (ρ, u, p) into a linearized kinetic distribution on the velocity grid:

```matlab
BC = (rho + v.*u + 0.5*(v.^2 - 1).*(p - rho)) .* M;
```

Here `M` is the standard Maxwellian. These distributions provide two things:

- **Ghost-cell values.** They give the values in the ghost cells at both ends of each edge.
- **Half-range moments.** Their half-range moments are the data `g` passed to the coupling functions. See [Junction coupling conditions](coupling-conditions.md).

## Built-in examples

Pass the example ID as the first argument of any solver, for example `global_netnondc_hf(2, tau, t_end, nx_inner)`. Any other ID raises the error `Unknown example. Choose 0, 1, 2, 3, 4 or 5.`

| Example | Edges `nE` | Nodes `nN` | Exterior edges (open end) | Boundary values used |
|---|---|---|---|---|
| 0 | 2 | 1 | 1 (`x = 1`), 2 (`x = 1`) | `pB = [1 2]`, `uB = [0 0]`, `rhoB = [1 1]` |
| 1 | 3 | 1 | 1, 2, 3 (all `x = 1`) | `pB = [1 1 2]`, `uB = 0`, `rhoB = 1` for all edges |
| 2 | 7 | 4 | 1 (`x = 0`), 7 (`x = 1`) | edge 1: p = 1, edge 7: p = 2; u = 0, ρ = 1 |
| 3 | 5 | 2 | 1 (`x = 0`), 3 (`x = 1`), 4 (`x = 0`), 5 (`x = 1`) | edges 1, 4: p = 1; edges 3, 5: p = 2; u = 0, ρ = 1 |
| 4 | 10 | 6 | 1 (`x = 0`), 10 (`x = 1`) | edge 1: p = 1, edge 10: p = 2; u = 0, ρ = 1 |
| 5 | 8 | 4 | 1 (`x = 0`), 4 (`x = 0`), 5 (`x = 1`), 8 (`x = 1`) | edges 1, 4: p = 1; edges 5, 8: p = 2; u = 0, ρ = 1 |

In every example, the boundary velocity is 0 and the boundary density is 1. Only the boundary pressure varies.

Example 0 is supported only by `kinetic_net_non` and the hard-coded branch of the coupling functions. The macroscopic solvers state that only `example > 0` is supported.

In the diagrams below, circles are nodes and rounded boxes are open ends with boundary data. Each arrow points from the edge end `x = 0` to the edge end `x = 1`.

### Example 0: one node, two edges

Both edges start at node 1. Their ends at `x = 1` carry the boundary pressures 1 and 2.

```mermaid
flowchart LR
  N1((node 1)) -- "edge 1" --> B1(["p = 1"])
  N1 -- "edge 2" --> B2(["p = 2"])
```

### Example 1: one junction, three edges

All three edges start at the single node, and each has an open end at `x = 1`.

```mermaid
flowchart LR
  N1((node 1)) -- "edge 1" --> B1(["p = 1"])
  N1 -- "edge 2" --> B2(["p = 1"])
  N1 -- "edge 3" --> B3(["p = 2"])
```

### Example 2: four nodes, seven edges

The network has one inflow end on edge 1 and one outflow end on edge 7. Edges 2 to 6 are inner edges.

```mermaid
flowchart LR
  B1(["p = 1"]) -- "edge 1" --> N1((node 1))
  N1 -- "edge 2" --> N2((node 2))
  N1 -- "edge 3" --> N3((node 3))
  N2 -- "edge 4" --> N3
  N2 -- "edge 5" --> N4((node 4))
  N3 -- "edge 6" --> N4
  N4 -- "edge 7" --> B7(["p = 2"])
```

### Example 3: two nodes, five edges

Edge 2 is the only inner edge. It runs from node 2 to node 1. The code comment for this example says that all boundary values except those of edge 2 are required.

```mermaid
flowchart LR
  B1(["p = 1"]) -- "edge 1" --> N1((node 1))
  N2((node 2)) -- "edge 2" --> N1
  N1 -- "edge 3" --> B3(["p = 2"])
  B4(["p = 1"]) -- "edge 4" --> N2
  N2 -- "edge 5" --> B5(["p = 2"])
```

### Example 4: six nodes, ten edges

Edges 1 and 10 are the only exterior edges. Edges 2 to 9 are inner edges.

```mermaid
flowchart LR
  B1(["p = 1"]) -- "edge 1" --> N1((node 1))
  N1 -- "edge 2" --> N2((node 2))
  N1 -- "edge 3" --> N3((node 3))
  N2 -- "edge 4" --> N3
  N2 -- "edge 5" --> N4((node 4))
  N3 -- "edge 6" --> N5((node 5))
  N5 -- "edge 7" --> N4
  N4 -- "edge 8" --> N6((node 6))
  N5 -- "edge 9" --> N6
  N6 -- "edge 10" --> B10(["p = 2"])
```

### Example 5: four nodes, eight edges

This network has four exterior edges:

- Edges 1 and 4 enter the network at their end `x = 0`.
- Edges 5 and 8 leave the network at their end `x = 1`.

```mermaid
flowchart LR
  B1(["p = 1"]) -- "edge 1" --> N1((node 1))
  N1 -- "edge 2" --> N2((node 2))
  N1 -- "edge 3" --> N3((node 3))
  B4(["p = 1"]) -- "edge 4" --> N2
  N3 -- "edge 5" --> B5(["p = 2"])
  N3 -- "edge 6" --> N4((node 4))
  N2 -- "edge 7" --> N4
  N4 -- "edge 8" --> B8(["p = 2"])
```

!!! note
    The code comment for example 5 says "only 1st and last value required". However, edges 4 and 5 also have `ad = 0`. The boundary-assignment loop therefore uses their entries as well: `pB(4) = 1`, `pB(5) = 2`, `rhoB(4) = rhoB(5) = 1`.

To define your own network, see [Adding a network example](../guides/add-network.md). The function itself is documented in [setup_network_topology](../reference/setup-network-topology.md).
