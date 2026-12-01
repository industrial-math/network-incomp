# Macroscopic coupling conditions

The functions `couplinghf` and `couplingm` compute the macroscopic state on every edge of the network from the kinetic data that enters at the nodes. Each function builds one linear system for the whole network, solves it, and returns a pressure `S`, a velocity `q` and a density `rho` for each edge.

## Why coupling conditions are needed

The macroscopic solvers do not solve the kinetic equation. They still need values at the nodes that are consistent with the kinetic coupling conditions. The repository derives these values from half-space (boundary-layer) problems. In the code they are approximated by a linear system that combines two kinds of equations:

- conditions at each node that link the edges meeting there,
- conditions at each exterior edge that link the macroscopic unknowns to half-range velocity moments of the incoming kinetic distribution.

There are two variants:

| Function | Approximation | Moments used | Used by |
|---|---|---|---|
| `couplinghf` | half-moment approximation | 0th, 1st and 2nd | `global_netnondc_hf`, `kinetic_net_non` |
| `couplingm` | Maxwellian node conditions | 1st and 2nd | `global_netnondc_m` |

```mermaid
flowchart LR
    T[setup_network_topology] --> S1[global_netnondc_hf]
    T --> S2[global_netnondc_m]
    T --> S3[kinetic_net_non]
    S1 -- "g = [rho1; u1; p1]" --> HF[couplinghf]
    S3 -- "g = [rho1; u1; p1]" --> HF
    S2 -- "g = [u1; p1]" --> M[couplingm]
    HF -- "S, q, rho" --> S1
    HF -- "S, q" --> S3
    M -- "S, q, rho" --> S2
```

## Signature

Both functions have the same interface:

```matlab
[S, q, rho] = couplinghf(example, g, nE, nN, N)
[S, q, rho] = couplingm(example, g, nE, nN, N)
```

| Argument | Validation | Meaning |
|---|---|---|
| `example` | `(1,1) double` | network example ID. `0` selects a hard-coded two-edge system. Every other value selects the general network assembly. |
| `g` | `(:,:) double` | half-range moments, one column per edge |
| `nE` | `(1,1) double` | number of edges |
| `nN` | `(1,1) double` | number of nodes |
| `N` | `cell` | node description with fields `iE`, `sign`, `ad` (see [Network representation](network-topology.md)) |

The outputs are row vectors of length `nE`:

`S`
:   coupled pressure per edge (the first `nE` unknowns)

`q`
:   coupled velocity per edge (unknowns `nE+1` to `2*nE`)

`rho`
:   coupled density per edge (unknowns `2*nE+1` to `3*nE`)

## Input moments `g`

The solvers compute the moments from the linearized Maxwellian boundary distributions `BC_L` and `BC_R` on the velocity grid `v` with spacing `dv`. The code comment describes these as the half-range moments "of the distribution entering each node". The integration range depends on the orientation of the edge:

- `N{iN}.sign(ie) < 0`: the edge ends at the node. The solver integrates `BC_L` over `v > 0`.
- otherwise: the edge starts at the node. The solver integrates `BC_R` over `v < 0`.

The moments are:

```matlab
rho1(IE) = sum(BC(IE, half))           * dv;   % 0th moment
u1(IE)   = sum(BC(IE, half) .* v_half) * dv;   % 1st moment
p1(IE)   = sum(BC(IE, half) .* v_half.^2) * dv; % 2nd moment
```

`global_netnondc_hf` and `kinetic_net_non` pass `g = [rho1; u1; p1]` (three rows). `global_netnondc_m` passes `g = [u1; p1]` (two rows).

## The linear system for general networks

The general branch runs for `example ≠ 0`. It loops over all nodes `iN` and over the edges `ie` attached to each node, and fills a matrix `A` and a right-hand side `b`.

### Unknowns

| Block | `couplinghf` | `couplingm` |
|---|---|---|
| `1 : nE` | `S` | `S` |
| `nE+1 : 2*nE` | `q` | `q` |
| `2*nE+1 : 3*nE` | `rho` | `rho` |
| `3*nE+1 : 4*nE` | a fourth unknown per edge, written `w` below | not present |
| system size | `4*nE` | `3*nE` |

The code does not name the fourth block in `couplinghf` and does not return it. The label `w` is used only on this page.

### Node equations

Each node has three rows, `(iN-1)*3 + 1` to `(iN-1)*3 + 3`, with zero right-hand side. The coefficients depend on the local position `ie = 1, 2, 3` of an edge at the node. Only these three positions are handled, so a node can have at most three edges. If `N{iN}.sign(ie) < 0`, the coefficients of `q` are negated. With `s_i = N{iN}.sign(i)`, the rows read:

| Row | Equation |
|---|---|
| 1 | `s1*q1 + s2*q2 + s3*q3 = 0` |
| 2 | `S1 + del1*s1*q1 - S2 - del1*s2*q2 = 0` |
| 3 | `S2 + del1*s2*q2 - S3 - del1*s3*q3 = 0` |

Here `1, 2, 3` stand for the edges `N{iN}.iE(1:3)`. The first row balances the orientation-weighted velocities. The other two rows require `S + del1*sign*q` to be equal on all edges at the node.

Both functions use the same node equations. Only the constant `del1` differs:

| | `del1` |
|---|---|
| `couplinghf` | `0.528767` |
| `couplingm` | `4/(3*sqrt(2*pi))` |

### Exterior edge equations

An edge with `N{iN}.ad(ie) == 0` is an exterior edge. Each exterior edge gets a block of rows after the `3*nN` node rows. The right-hand side of that block is `g(:, IE)`. Let `c = 1/sqrt(2*pi)` and `s = N{iN}.sign(ie)`.

=== "couplinghf (three rows)"

    | Row | Equation |
    |---|---|
    | 1 | `-s*c*q + rho/2 + K1*w = rho1` |
    | 2 | `-s*c/2*S + q/2 - s*c/2*rho - s/2*w = u1` |
    | 3 | `S/2 - 2*s*c*q - lambda*alpha/(2*gamma)*w = p1` |

    with `K1 = ((gamma*beta - alpha)/(alpha*gamma) - lambda)/2` and the constants

    ```matlab
    alpha  = (5*pi - 16) / (sqrt(2*pi) * (pi - 3));
    beta   = (3*pi - 10) / (pi - 3);
    gamma  = (3*pi - 8)  / (sqrt(2*pi) * (pi - 3));
    lambda = sqrt(alpha + 2*gamma) / (nthroot(2*pi, 4) * alpha);
    ```

=== "couplingm (two rows)"

    | Row | Equation |
    |---|---|
    | 1 | `-s*c/2*S + q/2 - s*c/2*rho = u1` |
    | 2 | `S/2 - 2*s*c*q = p1` |

    `couplingm` uses no further constants besides `del1`.

The rows in `couplingm` are the second and third rows of `couplinghf` without the fourth unknown `w`. The zeroth moment `rho1` does not enter `couplingm`.

### Inner edges

An edge with `N{iN}.ad(ie) > 0` connects two nodes. It gets no moment equations. To keep the system regular, the code adds dummy equations. It adds them only once per inner edge, at the node for which `ad > iN`, and fills them from the last rows of `A` upwards:

- `couplinghf`: two rows, `rho = 0` and `w = 0` for that edge,
- `couplingm`: one row, `rho = 0` for that edge.

The returned `rho` is therefore zero on inner edges. The macroscopic solvers use `rho` only at exterior edge ends.

With three node rows per node, the system is square:

- `couplinghf`: 3 rows per exterior edge and 2 rows per inner edge give `4*nE` rows.
- `couplingm`: 2 rows per exterior edge and 1 row per inner edge give `3*nE` rows.

### Solving

`couplinghf` solves the general system with `m = A \ b`. `couplingm` uses `m = linsolve(A, b)`. Both then split `m` into `S`, `q` and `rho`.

## The two-edge case: example 0

For `example == 0`, both functions use the same hard-coded 8×8 system and solve it with `linsolve`. It has two edges and four unknowns per edge (`S`, `q`, `rho`, `w`), in both `couplinghf` and `couplingm`. The constants are those of `couplinghf`, except that `del1 = 4/sqrt(2*pi)`.

- Rows 1–3 and 4–6 are the three exterior-edge equations of `couplinghf` with `s = +1` for edge 1 and edge 2. Their right-hand sides are `g(:,1)` and `g(:,2)`.
- Row 7: `q1 + q2 = 0`.
- Row 8: `S1 - S2 + del1*(q1 + q2) = 0`.

This branch does not read `N`. It always uses the first two columns of `g` and three moments per edge.

!!! note
    In the example 0 branch, `couplingm` also reads three rows of `g` (`b(1:3,1) = g(:,1)`). `global_netnondc_m` passes only two rows. The macroscopic solvers support only `example > 0`. `kinetic_net_non` calls `couplinghf` for example 0.

## How the results are used

- In `global_netnondc_hf` and `global_netnondc_m`, the output is stored as `[p_coup, u_coup, rho_coup]`.
  - `p_coup` and `u_coup` are copied to every cell of an edge as the constant fields `pI` and `uI`.
  - `rho_coup` sets the Dirichlet value `z = pI - a^2*rho_coup` at the exterior end of each exterior edge.

  See [Diffusion-limit solver and Schwarz iteration](diffusion-limit-solver.md).
- In `kinetic_net_non`, `[p_coup, u_coup] = couplinghf(...)` gives the velocity and pressure of the well-prepared initial distribution. See [Kinetic BGK model and node coupling](kinetic-model.md).
