# Network examples

`setup_network_topology.m` defines six built-in networks, numbered 0 to 5. You select one with the `example` argument of every solver. This page lists the edges, nodes, connectivity and boundary values of each one.

For the meaning of `nE`, `nN`, `iE`, `sign` and `ad`, see [Network topology](../concepts/network-topology.md). In short:

`sign`
:   `+1` if the edge starts at the node (its end `x = 0` lies there), `-1` if the edge ends at the node (its end `x = 1` lies there).

`ad`
:   `0` if the other end of the edge is an exterior boundary end, otherwise the index of the node at the other end.

Every edge is parametrised on `[0, 1]`. In the graphs below, an arrow points from the edge's `x = 0` end to its `x = 1` end. Boxes labelled with `pB` mark exterior edge ends and show the pressure prescribed there.

To inspect an example in MATLAB, call the function from the `scr/` folder:

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(2);
N{1}   % fields iE, sign, ad of node 1
```

## Overview

| Example | Edges `nE` | Nodes `nN` | Exterior edges | `pB` at the exterior ends | Supported by |
|---|---|---|---|---|---|
| 0 | 2 | 1 | 1, 2 | 1, 2 | `kinetic_net_non`, `ex0_netnondc_hf` |
| 1 | 3 | 1 | 1, 2, 3 | 1, 1, 2 | all solvers |
| 2 | 7 | 4 | 1, 7 | 1, 2 | all solvers |
| 3 | 5 | 2 | 1, 3, 4, 5 | 1, 2, 1, 2 | all solvers |
| 4 | 10 | 6 | 1, 10 | 1, 2 | all solvers |
| 5 | 8 | 4 | 1, 4, 5, 8 | 1, 1, 2, 2 | all solvers |

In every example, `uB` is `0` and `rhoB` is `1` at all exterior ends. The inside of each edge starts from the fixed state `rho = p = 1`, `u = 0` (set in the solvers). The flow is therefore driven by the differences in `pB` at the exterior ends.

### Which boundary values are read

`pB`, `uB` and `rhoB` have one entry per edge. The solvers read an entry only for exterior edges, that is, edges with `ad = 0` at their node:

- If the edge starts at the node (`sign = +1`), the value is used at its exterior end `x = 1`.
- If the edge ends at the node (`sign = -1`), the value is used at its exterior end `x = 0`.

Entries of inner edges are overwritten by the initial state and have no effect. In the code they are set to `0`.

!!! note "Example 5"
    The comment in `setup_network_topology.m` for example 5 reads "only 1st and last value required". Edges 4 and 5 are also exterior edges (`ad = 0`), so the solvers read `pB(4) = 1` and `pB(5) = 2` as well.

## Example 0: two edges at one node

```mermaid
graph LR
    N1((N1)) -->|e1| b1["pB = 1"]
    N1 -->|e2| b2["pB = 2"]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2]` | `[1 1]` | `[0 0]` |

Boundary values: `pB = [1 2]`, `uB = [0 0]`, `rhoB = [1 1]`.

!!! warning "global_netnondc_hf and global_netnondc_m do not support example 0"
    The headers of `global_netnondc_hf` and `global_netnondc_m` state that only `example > 0` is supported and that example 0 has its own solver. That solver is `ex0_netnondc_hf` (`scr/ex0_netnondc_hf.m`).

    Example 0 is handled in these places:

    - `kinetic_net_non`. For two edges, the node transmission matrix is `C3 = ones(2) - eye(2)`, so all of the distribution leaving one edge enters the other.
    - `ex0_netnondc_hf`. It calls the `case 0` branch of `couplinghf` and couples the two edges at the node with Robin transmission conditions and a Schwarz iteration.
    - The `case 0` branches of `couplinghf` and `couplingm`. Each solves a fixed 8×8 linear system for the two edges. `kinetic_net_non` calls `couplinghf` to build its initial condition.

    See [Coupling conditions](../concepts/coupling-conditions.md).

## Example 1: three edges at one node

```mermaid
graph LR
    N1((N1)) -->|e1| b1["pB = 1"]
    N1 -->|e2| b2["pB = 1"]
    N1 -->|e3| b3["pB = 2"]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2 3]` | `[1 1 1]` | `[0 0 0]` |

Boundary values: `pB = [1 1 2]`, `uB = [0 0 0]`, `rhoB = [1 1 1]`. All three values are used.

## Example 2: seven edges, four nodes

```mermaid
graph LR
    b1["pB = 1"] -->|e1| N1((N1))
    N1 -->|e2| N2((N2))
    N1 -->|e3| N3((N3))
    N2 -->|e4| N3
    N2 -->|e5| N4((N4))
    N3 -->|e6| N4
    N4 -->|e7| b7["pB = 2"]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2 3]` | `[-1 1 1]` | `[0 2 3]` |
| 2 | `[2 4 5]` | `[-1 1 1]` | `[1 3 4]` |
| 3 | `[3 4 6]` | `[-1 -1 1]` | `[1 2 4]` |
| 4 | `[5 6 7]` | `[-1 -1 1]` | `[2 3 0]` |

Boundary values: `pB = [1 0 0 0 0 0 2]`, `uB = [0 0 0 0 0 0 0]`, `rhoB = [1 0 0 0 0 0 1]`. Only the entries of edges 1 and 7 are used.

## Example 3: five edges, two nodes

```mermaid
graph LR
    b1["pB = 1"] -->|e1| N1((N1))
    N2((N2)) -->|e2| N1
    N1 -->|e3| b3["pB = 2"]
    b4["pB = 1"] -->|e4| N2
    N2 -->|e5| b5["pB = 2"]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2 3]` | `[-1 -1 1]` | `[0 2 0]` |
| 2 | `[2 4 5]` | `[1 -1 1]` | `[1 0 0]` |

Boundary values: `pB = [1 0 2 1 2]`, `uB = [0 0 0 0 0]`, `rhoB = [1 0 1 1 1]`. All entries except those of the inner edge 2 are used.

## Example 4: ten edges, six nodes

```mermaid
graph LR
    b1["pB = 1"] -->|e1| N1((N1))
    N1 -->|e2| N2((N2))
    N1 -->|e3| N3((N3))
    N2 -->|e4| N3
    N2 -->|e5| N4((N4))
    N3 -->|e6| N5((N5))
    N5 -->|e7| N4
    N4 -->|e8| N6((N6))
    N5 -->|e9| N6
    N6 -->|e10| b10["pB = 2"]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2 3]` | `[-1 1 1]` | `[0 2 3]` |
| 2 | `[2 4 5]` | `[-1 1 1]` | `[1 3 4]` |
| 3 | `[3 4 6]` | `[-1 -1 1]` | `[1 2 5]` |
| 4 | `[5 7 8]` | `[-1 -1 1]` | `[2 5 6]` |
| 5 | `[6 7 9]` | `[-1 1 1]` | `[3 4 6]` |
| 6 | `[8 9 10]` | `[-1 -1 1]` | `[4 5 0]` |

Boundary values: `pB = [1 0 0 0 0 0 0 0 0 2]`, `uB` all zero, `rhoB = [1 0 0 0 0 0 0 0 0 1]`. Only the entries of edges 1 and 10 are used.

## Example 5: eight edges, four nodes

```mermaid
graph LR
    b1["pB = 1"] -->|e1| N1((N1))
    N1 -->|e2| N2((N2))
    N1 -->|e3| N3((N3))
    b4["pB = 1"] -->|e4| N2
    N3 -->|e5| b5["pB = 2"]
    N3 -->|e6| N4((N4))
    N2 -->|e7| N4
    N4 -->|e8| b8["pB = 2"]
```

| Node | `iE` | `sign` | `ad` |
|---|---|---|---|
| 1 | `[1 2 3]` | `[-1 1 1]` | `[0 2 3]` |
| 2 | `[2 4 7]` | `[-1 -1 1]` | `[1 0 4]` |
| 3 | `[3 5 6]` | `[-1 1 1]` | `[1 0 4]` |
| 4 | `[6 7 8]` | `[-1 -1 1]` | `[3 2 0]` |

Boundary values: `pB = [1 0 0 1 2 0 0 2]`, `uB` all zero, `rhoB = [1 0 0 1 1 0 0 1]`. The entries of the exterior edges 1, 4, 5 and 8 are used.

## Unknown examples

Any other value of `example` stops the run with this error:

```text
Unknown example. Choose 0, 1, 2, 3, 4 or 5.
```

To define your own network, see [Adding a network](../extending/add-network.md).
