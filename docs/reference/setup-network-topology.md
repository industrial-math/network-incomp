# setup_network_topology

`setup_network_topology` returns the description of a built-in network: the number of edges and nodes, how the edges are attached to the nodes, and the macroscopic boundary values at the exterior edge ends. All three solvers call it first. The coupling functions use its node structure.

## Signature

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(example)
```

The function has no `arguments` block, so it does not validate its input. Any value of `example` that is not one of the listed IDs raises the error described in [Errors](#errors).

## Callers

| Caller | Uses |
| --- | --- |
| [`kinetic_net_non`](kinetic-net-non.md) | All outputs |
| [`global_netnondc_hf`](global-netnondc-hf.md) | All outputs |
| [`global_netnondc_m`](global-netnondc-m.md) | All outputs |
| [`couplinghf`, `couplingm`](coupling-functions.md) | `nE`, `nN` and `N`, which the solvers pass on to them |

## Input

`example`
:   ID of the network. Valid values are `0`, `1`, `2`, `3`, `4` and `5`. The macroscopic solvers only support `example > 0`. See [Valid examples](#valid-examples).

## Outputs

| Output | Shape | Meaning |
| --- | --- | --- |
| `nE` | scalar | Number of edges. Every edge is the interval [0, 1]. |
| `nN` | scalar | Number of nodes (junctions). |
| `N` | 1 × `nN` cell array of structs | Node structure. `N{iN}` describes node `iN`. See [Node structs](#node-structs). |
| `pB` | 1 × `nE` | Boundary pressure for each edge |
| `uB` | 1 × `nE` | Boundary velocity for each edge |
| `rhoB` | 1 × `nE` | Boundary density for each edge |

`pB`, `uB` and `rhoB` have one entry per edge. The solvers only read the entries of exterior edges. The other entries are placeholders, usually `0`. See [Used boundary values](#used-boundary-values).

## Node structs

Each `N{iN}` has three fields. They are row vectors of equal length, with one entry per edge attached to node `iN`. Example 0 has two entries; all other examples have three. Entry `ie` of each field refers to the same edge.

`iE`
:   Indices of the edges attached to the node.

`sign`
:   Orientation of the edge at this node. `+1` means the edge starts at the node, so its end at `x = 0` lies at the node. `-1` means the edge ends at the node, so its end at `x = 1` lies at the node. The code comment calls these "outgoing" (`1`) and "ingoing" (`-1`).

`ad`
:   `0` if the edge is an exterior edge, meaning its other end is a boundary of the network. Otherwise, the index of the node at the other end of the edge.

An inner edge appears in two node structs. At one node its `sign` is `+1` and at the other node it is `-1`. In each struct, `ad` holds the index of the other node.

For an exterior edge, the boundary end is the end not attached to the node:

- `sign = -1`: the boundary is at `x = 0`.
- `sign = +1`: the boundary is at `x = 1`.

For more background, see [Networks, edges and nodes](../concepts/network-topology.md).

## Valid examples

| `example` | `nE` | `nN` | Exterior edges | Inner edges |
| --- | --- | --- | --- | --- |
| 0 | 2 | 1 | 1, 2 | none |
| 1 | 3 | 1 | 1, 2, 3 | none |
| 2 | 7 | 4 | 1, 7 | 2, 3, 4, 5, 6 |
| 3 | 5 | 2 | 1, 3, 4, 5 | 2 |
| 4 | 10 | 6 | 1, 10 | 2–9 |
| 5 | 8 | 4 | 1, 4, 5, 8 | 2, 3, 6, 7 |

!!! note "Example 0"
    Example 0 is the only network with a node of two edges. [`kinetic_net_non`](kinetic-net-non.md) accepts it. The macroscopic solvers are documented for `example > 0` only, and the coupling functions use a separate, hard-coded linear system for it.

### Node data per example

=== "0"

    | Node | `iE` | `sign` | `ad` |
    | --- | --- | --- | --- |
    | 1 | `[1 2]` | `[1 1]` | `[0 0]` |

=== "1"

    | Node | `iE` | `sign` | `ad` |
    | --- | --- | --- | --- |
    | 1 | `[1 2 3]` | `[1 1 1]` | `[0 0 0]` |

=== "2"

    | Node | `iE` | `sign` | `ad` |
    | --- | --- | --- | --- |
    | 1 | `[1 2 3]` | `[-1 1 1]` | `[0 2 3]` |
    | 2 | `[2 4 5]` | `[-1 1 1]` | `[1 3 4]` |
    | 3 | `[3 4 6]` | `[-1 -1 1]` | `[1 2 4]` |
    | 4 | `[5 6 7]` | `[-1 -1 1]` | `[2 3 0]` |

=== "3"

    | Node | `iE` | `sign` | `ad` |
    | --- | --- | --- | --- |
    | 1 | `[1 2 3]` | `[-1 -1 1]` | `[0 2 0]` |
    | 2 | `[2 4 5]` | `[1 -1 1]` | `[1 0 0]` |

=== "4"

    | Node | `iE` | `sign` | `ad` |
    | --- | --- | --- | --- |
    | 1 | `[1 2 3]` | `[-1 1 1]` | `[0 2 3]` |
    | 2 | `[2 4 5]` | `[-1 1 1]` | `[1 3 4]` |
    | 3 | `[3 4 6]` | `[-1 -1 1]` | `[1 2 5]` |
    | 4 | `[5 7 8]` | `[-1 -1 1]` | `[2 5 6]` |
    | 5 | `[6 7 9]` | `[-1 1 1]` | `[3 4 6]` |
    | 6 | `[8 9 10]` | `[-1 -1 1]` | `[4 5 0]` |

=== "5"

    | Node | `iE` | `sign` | `ad` |
    | --- | --- | --- | --- |
    | 1 | `[1 2 3]` | `[-1 1 1]` | `[0 2 3]` |
    | 2 | `[2 4 7]` | `[-1 -1 1]` | `[1 0 4]` |
    | 3 | `[3 5 6]` | `[-1 1 1]` | `[1 0 4]` |
    | 4 | `[6 7 8]` | `[-1 -1 1]` | `[3 2 0]` |

## Used boundary values

The solvers apply `pB(IE)`, `uB(IE)` and `rhoB(IE)` only at the boundary end of exterior edges, that is, edges with `ad = 0`. Inner edges never read these entries. Every edge starts from `rho = 1`, `u = 0`, `p = 1`. These initial values are set in the solvers, not in this function.

| `example` | `pB` | `uB` | `rhoB` | Entries used | Code comment |
| --- | --- | --- | --- | --- | --- |
| 0 | `[1 2]` | `[0 0]` | `[1 1]` | 1, 2 | none |
| 1 | `[1 1 2]` | `[0 0 0]` | `[1 1 1]` | 1, 2, 3 | "all values required" |
| 2 | `[1 0 0 0 0 0 2]` | all `0` | `[1 0 0 0 0 0 1]` | 1, 7 | "only 1st and last value required" |
| 3 | `[1 0 2 1 2]` | all `0` | `[1 0 1 1 1]` | 1, 3, 4, 5 | "all except 2" |
| 4 | `[1 0 0 0 0 0 0 0 0 2]` | all `0` | `[1 0 0 0 0 0 0 0 0 1]` | 1, 10 | none |
| 5 | `[1 0 0 1 2 0 0 2]` | all `0` | `[1 0 0 1 1 0 0 1]` | 1, 4, 5, 8 | "only 1st and last value required" |

!!! warning "Comment in example 5"
    The code comment for example 5 says that only the first and last values are required. However, edges 4 and 5 are also exterior edges (`ad = 0` at nodes 2 and 3), so the solvers read their entries as well. The arrays contain non-zero values for edges 1, 4, 5 and 8.

## Errors

For any other value of `example`, the function stops with:

```text
Unknown example. Choose 0, 1, 2, 3, 4 or 5.
```

## Usage

Run the function from `scr/` to inspect a network:

```matlab
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(3);
N{2}
```

To add your own network, see [Adding a network example](../guides/add-network.md).
