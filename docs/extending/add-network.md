# Adding a network

A network topology is a numbered branch in `src/setup_network_topology.m`. To add one, add an `elseif` branch with a new example ID and describe the edges, nodes and boundary states in the same form as the built-in examples.

All three solvers call `setup_network_topology(example)` and accept any ID that the function knows. You do not need to change the solvers. The coupling functions and the macroscopic solvers do expect a particular structure, so a new network has to follow the rules on this page.

## What a branch defines

Each branch sets the six return values of `setup_network_topology`:

| Variable | Meaning |
| --- | --- |
| `nE` | Number of edges. Each edge is parametrised on `[0, 1]`. |
| `nN` | Number of nodes (junctions). |
| `N{iN}.iE` | Indices of the edges attached to node `iN`. |
| `N{iN}.sign` | One entry per attached edge. `+1` if the edge starts at the node (`x = 0`), `-1` if it ends there (`x = 1`). |
| `N{iN}.ad` | One entry per attached edge. `0` if the other end of the edge is an exterior boundary, otherwise the index of the node at the other end. |
| `pB`, `uB`, `rhoB` | Row vectors of length `nE` with the pressure, velocity and density at the exterior edge ends. |

[Network topology](../concepts/network-topology.md) explains these fields in more detail. [Network examples](../reference/examples.md) lists the built-in networks 0 to 5.

## Steps

1. **Choose a new ID.** Use a number that is not yet taken, for example `6`. Do not use `0`. The solvers and coupling functions treat `example == 0` as the special two-edge case. Any other value uses the general three-edge branch.

2. **Add the branch** before the final `else` in `src/setup_network_topology.m`.

3. **Number the edges and nodes.** Each edge must have a fixed orientation:
    - An **inner edge** connects two nodes. List it in `iE` at both nodes. Give it `sign = 1` at the node where it starts and `sign = -1` at the node where it ends. Its `ad` entry at each node must be the index of the other node.
    - An **exterior edge** is attached to one node only. List it in `iE` at that node with `ad = 0`. Its `sign` determines which end is the exterior boundary. With `sign = -1` the exterior end is `x = 0`. With `sign = 1` it is `x = 1`.

4. **Set the boundary states.** Give `pB`, `uB` and `rhoB` meaningful values at the indices of the exterior edges. The solvers never read the entries of inner edges, so the built-in examples set them to `0`.

5. **Update the error message** in the final `else` so that it lists the new ID:

    ```matlab
    else
        error('Unknown example. Choose 0, 1, 2, 3, 4, 5 or 6.');
    end
    ```

## Example

The following branch describes a triangle of three nodes. Inner edges 4, 5 and 6 connect the nodes. Exterior edges 1, 2 and 3 are attached one per node. Every node has exactly three edges.

```mermaid
graph LR
    B1(( )) -- "1" --> N1((1))
    N1 -- "4" --> N2((2))
    N2 -- "5" --> N3((3))
    N1 -- "6" --> N3
    N2 -- "2" --> B2(( ))
    N3 -- "3" --> B3(( ))
```

```matlab
elseif (example == 6)
    nE = 6;
    nN = 3;

    N{1}.iE = [1 4 6];    N{1}.sign = [-1 1 1];    N{1}.ad = [0 2 3];
    N{2}.iE = [4 5 2];    N{2}.sign = [-1 1 1];    N{2}.ad = [1 3 0];
    N{3}.iE = [5 6 3];    N{3}.sign = [-1 -1 1];   N{3}.ad = [2 1 0];

    pB = [1 2 2 0 0 0];   % only exterior edges 1, 2, 3 are used
    uB = [0 0 0 0 0 0];
    rhoB = [1 1 1 0 0 0];
```

Check the branch against the rules above:

- Inner edge 4 has `sign = 1, ad = 2` at node 1 and `sign = -1, ad = 1` at node 2.
- Inner edge 5 has `sign = 1, ad = 3` at node 2 and `sign = -1, ad = 2` at node 3.
- Inner edge 6 has `sign = 1, ad = 3` at node 1 and `sign = -1, ad = 1` at node 3.
- Edge 1 ends at node 1 (`sign = -1`), so its exterior end is `x = 0`.
- Edges 2 and 3 start at their nodes (`sign = 1`), so their exterior ends are `x = 1`.

This branch only illustrates the structure. It has not been run as a validated test case. Check the results of a first run before you rely on it.

## How the boundary values are used

The solvers fix the initial state on every edge to `rho = 1`, `u = 0`, `p = 1`. They then assign the boundary distributions by edge orientation:

- An edge that ends at a node (`sign = -1`) gets the initial state at `x = 1`. If its `ad` is `0`, it gets `rhoB`, `uB`, `pB` at `x = 0`.
- Every other edge keeps `rhoB`, `uB`, `pB` at `x = 1` and the initial state at `x = 0`.

For an inner edge, the end node overwrites the `x = 1` value with the initial state, so its `pB`, `uB` and `rhoB` entries are never read.

## Constraints

!!! warning "Exactly three edges per node"
    The general branch of `couplinghf.m` and `couplingm.m` writes three node equations per node. It handles edge positions 1, 2 and 3 in `N{iN}.iE` in a `switch ie` statement with `case 1`, `case 2` and `case 3`. A fourth edge at a node gets no node equations.

    In `global_netnondc_hf.m` and `global_netnondc_m.m`, the coupling constants are stored in `Cij = zeros(3, 3, nN)`. Each node fills a 3 × 3 block. Both solvers check at the start that every node has exactly three edges and stop with an error (`notThreeEdges`) otherwise. The coupling functions also stop if the number of equations does not match the number of unknowns. The kinetic solver uses the equal-split matrix `C3 = (ones(3) - eye(3)) / 2`.

    Give every node exactly three edges.

!!! warning "Matching `ad` entries for inner edges"
    The coupling functions add the extra ("dummy") equations for an inner edge only at the node where `ad > iN`. Each inner edge must therefore list the correct neighbouring node at both of its ends.

    The global linear system is square only if both of the following hold:

    - every exterior edge appears exactly once, and
    - every inner edge appears exactly twice, once with `sign = 1` and once with `sign = -1`.

    The system has `4*nE` unknowns in `couplinghf` and `3*nE` in `couplingm`. If an `ad` or `sign` entry is wrong, the number of equations no longer matches the number of unknowns, and the coupling function stops with an error (`couplinghf:rowCount` or `couplingm:rowCount`). The count can still match with a wrong `ad` entry, so check the topology by hand as well; a nearly singular coupling matrix gives an `illConditioned` warning.

!!! note "Unknown IDs"
    An ID without a branch reaches the final `else` and stops with `error('Unknown example. ...')`. If you forget to add your ID to that message, the error still triggers correctly but lists the wrong choices.

## Running the new network

Call the solvers with the new ID, for example:

```matlab
kinetic_net_non(6, epsilon, tau, t_end, nx_inner)
global_netnondc_hf(6, tau, t_end, nx_inner)
global_netnondc_m(6, tau, t_end, nx_inner)
```

The example number becomes part of the output file names. See [Output files](../reference/output-files.md) for the naming patterns. [Coupling conditions](../concepts/coupling-conditions.md) describes how the node equations use the topology. If a run warns about the Schwarz iteration or the alpha optimisation, see [Troubleshooting](../troubleshooting.md).
