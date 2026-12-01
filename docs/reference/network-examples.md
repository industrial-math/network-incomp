# Network examples

`setup_network_topology(example)` defines six built-in networks, numbered 0 to 5. This page lists the structure and the boundary states of each one, as set in `scr/setup_network_topology.m`.

For the meaning of the fields `iE`, `sign` and `ad`, see [Network representation](../concepts/network-topology.md). To add your own network, see [Adding a network example](../usage/custom-networks.md).

## Reading the tables

Every edge is the interval [0, 1]. The orientation of an edge follows from `N{iN}.sign`:

- `sign = +1`: the edge starts at node `iN`, so its end x = 0 lies at the node. The code comment calls this "outgoing".
- `sign = -1`: the edge ends at node `iN`, so its end x = 1 lies at the node. The code comment calls this "ingoing".

An edge with `ad = 0` is an exterior edge. One end is attached to a node, and the other end is a free boundary. An edge with `ad > 0` is an inner edge, and `ad` is the index of the node at its other end.

`pB`, `uB` and `rhoB` hold one macroscopic state (pressure, velocity, density) per edge. The solvers apply this state at the free end of an exterior edge:

- If an exterior edge starts at its node, the state is applied at x = 1.
- If an exterior edge ends at its node, the state is applied at x = 0.

Entries for inner edges are not read. Both ends of an inner edge receive the initial state ρ = 1, u = 0, p = 1, which all solvers use on every edge. In the tables below, entries that the solvers do not read are marked "unused".

In the diagrams, arrows point from x = 0 to x = 1 of each edge. `N1`, `N2`, … are nodes, and `boundary` marks a free edge end.

## Summary

| Example | Edges `nE` | Nodes `nN` | Exterior edges | Inner edges | Usable with |
|---|---|---|---|---|---|
| 0 | 2 | 1 | 1, 2 | none | `kinetic_net_non`, `couplinghf`, `couplingm` |
| 1 | 3 | 1 | 1, 2, 3 | none | all solvers |
| 2 | 7 | 4 | 1, 7 | 2–6 | all solvers |
| 3 | 5 | 2 | 1, 3, 4, 5 | 2 | all solvers |
| 4 | 10 | 6 | 1, 10 | 2–9 | all solvers |
| 5 | 8 | 4 | 1, 4, 5, 8 | 2, 3, 6, 7 | all solvers |

!!! note "Example 0 and the macroscopic solvers"
    `global_netnondc_hf` and `global_netnondc_m` state that they support only `example > 0`, meaning junctions of three edges. Example 0 is a single node with two edges. `couplinghf`, `couplingm` and `kinetic_net_non` each have a separate branch for this case.

Any other value of `example` stops with the error:

```text
Unknown example. Choose 0, 1, 2, 3, 4 or 5.
```

## Example 0

Two edges that both start at a single node.

```mermaid
graph LR
  N1((N1)) -->|e1| b1[boundary]
  N1 -->|e2| b2[boundary]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2]` | `[1 1]` | `[0 0]` |

| Edge | x = 0 | x = 1 | `pB` | `uB` | `rhoB` |
|---|---|---|---|---|---|
| 1 | N1 | boundary | 1 | 0 | 1 |
| 2 | N1 | boundary | 2 | 0 | 1 |

## Example 1

A single junction of three edges, all starting at the node. The code comment states "all values required".

```mermaid
graph LR
  N1((N1)) -->|e1| b1[boundary]
  N1 -->|e2| b2[boundary]
  N1 -->|e3| b3[boundary]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2 3]` | `[1 1 1]` | `[0 0 0]` |

| Edge | x = 0 | x = 1 | `pB` | `uB` | `rhoB` |
|---|---|---|---|---|---|
| 1 | N1 | boundary | 1 | 0 | 1 |
| 2 | N1 | boundary | 1 | 0 | 1 |
| 3 | N1 | boundary | 2 | 0 | 1 |

The source file also contains an alternative set of boundary values for this example in a comment (`pB = [1 2 3]`, `uB = [0 0 0]`, `rhoB = [0 0 0]`). That set is not active.

## Example 2

Four nodes and seven edges, with one inflow edge and one outflow edge. The code comment states "only 1st and last value required".

```mermaid
graph LR
  b1[boundary] -->|e1| N1((N1))
  N1 -->|e2| N2((N2))
  N1 -->|e3| N3((N3))
  N2 -->|e4| N3
  N2 -->|e5| N4((N4))
  N3 -->|e6| N4
  N4 -->|e7| b7[boundary]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2 3]` | `[-1 1 1]` | `[0 2 3]` |
| 2 | `[2 4 5]` | `[-1 1 1]` | `[1 3 4]` |
| 3 | `[3 4 6]` | `[-1 -1 1]` | `[1 2 4]` |
| 4 | `[5 6 7]` | `[-1 -1 1]` | `[2 3 0]` |

| Edge | x = 0 | x = 1 | `pB` | `uB` | `rhoB` |
|---|---|---|---|---|---|
| 1 | boundary | N1 | 1 | 0 | 1 |
| 2 | N1 | N2 | 0 (unused) | 0 (unused) | 0 (unused) |
| 3 | N1 | N3 | 0 (unused) | 0 (unused) | 0 (unused) |
| 4 | N2 | N3 | 0 (unused) | 0 (unused) | 0 (unused) |
| 5 | N2 | N4 | 0 (unused) | 0 (unused) | 0 (unused) |
| 6 | N3 | N4 | 0 (unused) | 0 (unused) | 0 (unused) |
| 7 | N4 | boundary | 2 | 0 | 1 |

## Example 3

Two nodes joined by one inner edge, with two exterior edges at each node. The code comment states "all except 2", so every entry except the one for inner edge 2 is required.

```mermaid
graph LR
  b1[boundary] -->|e1| N1((N1))
  N2((N2)) -->|e2| N1
  N1 -->|e3| b3[boundary]
  b4[boundary] -->|e4| N2
  N2 -->|e5| b5[boundary]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2 3]` | `[-1 -1 1]` | `[0 2 0]` |
| 2 | `[2 4 5]` | `[1 -1 1]` | `[1 0 0]` |

| Edge | x = 0 | x = 1 | `pB` | `uB` | `rhoB` |
|---|---|---|---|---|---|
| 1 | boundary | N1 | 1 | 0 | 1 |
| 2 | N2 | N1 | 0 (unused) | 0 (unused) | 0 (unused) |
| 3 | N1 | boundary | 2 | 0 | 1 |
| 4 | boundary | N2 | 1 | 0 | 1 |
| 5 | N2 | boundary | 2 | 0 | 1 |

## Example 4

Six nodes and ten edges, with one inflow edge and one outflow edge. The source has no comment on required entries. Only edges 1 and 10 are exterior, so only their entries are read.

```mermaid
graph LR
  b1[boundary] -->|e1| N1((N1))
  N1 -->|e2| N2((N2))
  N1 -->|e3| N3((N3))
  N2 -->|e4| N3
  N2 -->|e5| N4((N4))
  N3 -->|e6| N5((N5))
  N5 -->|e7| N4
  N4 -->|e8| N6((N6))
  N5 -->|e9| N6
  N6 -->|e10| b10[boundary]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2 3]` | `[-1 1 1]` | `[0 2 3]` |
| 2 | `[2 4 5]` | `[-1 1 1]` | `[1 3 4]` |
| 3 | `[3 4 6]` | `[-1 -1 1]` | `[1 2 5]` |
| 4 | `[5 7 8]` | `[-1 -1 1]` | `[2 5 6]` |
| 5 | `[6 7 9]` | `[-1 1 1]` | `[3 4 6]` |
| 6 | `[8 9 10]` | `[-1 -1 1]` | `[4 5 0]` |

| Edge | x = 0 | x = 1 | `pB` | `uB` | `rhoB` |
|---|---|---|---|---|---|
| 1 | boundary | N1 | 1 | 0 | 1 |
| 2 | N1 | N2 | 0 (unused) | 0 (unused) | 0 (unused) |
| 3 | N1 | N3 | 0 (unused) | 0 (unused) | 0 (unused) |
| 4 | N2 | N3 | 0 (unused) | 0 (unused) | 0 (unused) |
| 5 | N2 | N4 | 0 (unused) | 0 (unused) | 0 (unused) |
| 6 | N3 | N5 | 0 (unused) | 0 (unused) | 0 (unused) |
| 7 | N5 | N4 | 0 (unused) | 0 (unused) | 0 (unused) |
| 8 | N4 | N6 | 0 (unused) | 0 (unused) | 0 (unused) |
| 9 | N5 | N6 | 0 (unused) | 0 (unused) | 0 (unused) |
| 10 | N6 | boundary | 2 | 0 | 1 |

## Example 5

Four nodes and eight edges. Besides the inflow edge 1 and the outflow edge 8, nodes 2 and 3 each have one more exterior edge.

```mermaid
graph LR
  b1[boundary] -->|e1| N1((N1))
  N1 -->|e2| N2((N2))
  N1 -->|e3| N3((N3))
  b4[boundary] -->|e4| N2
  N3 -->|e5| b5[boundary]
  N3 -->|e6| N4((N4))
  N2 -->|e7| N4
  N4 -->|e8| b8[boundary]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2 3]` | `[-1 1 1]` | `[0 2 3]` |
| 2 | `[2 4 7]` | `[-1 -1 1]` | `[1 0 4]` |
| 3 | `[3 5 6]` | `[-1 1 1]` | `[1 0 4]` |
| 4 | `[6 7 8]` | `[-1 -1 1]` | `[3 2 0]` |

| Edge | x = 0 | x = 1 | `pB` | `uB` | `rhoB` |
|---|---|---|---|---|---|
| 1 | boundary | N1 | 1 | 0 | 1 |
| 2 | N1 | N2 | 0 (unused) | 0 (unused) | 0 (unused) |
| 3 | N1 | N3 | 0 (unused) | 0 (unused) | 0 (unused) |
| 4 | boundary | N2 | 1 | 0 | 1 |
| 5 | N3 | boundary | 2 | 0 | 1 |
| 6 | N3 | N4 | 0 (unused) | 0 (unused) | 0 (unused) |
| 7 | N2 | N4 | 0 (unused) | 0 (unused) | 0 (unused) |
| 8 | N4 | boundary | 2 | 0 | 1 |

!!! warning "Code comment and exterior edges"
    The comment next to `pB` in this example says "only 1st and last value required". Edges 4 and 5 are exterior as well (`ad = 0` at nodes 2 and 3). The solvers therefore also read their entries: `pB = 1`, `rhoB = 1` at x = 0 of edge 4, and `pB = 2`, `rhoB = 1` at x = 1 of edge 5.
