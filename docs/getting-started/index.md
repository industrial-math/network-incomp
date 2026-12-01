# Installation and requirements

network-incomp is a set of MATLAB functions that you run directly from the `scr/` folder. This page shows how to get the code, which MATLAB features it uses, and why MATLAB's working directory must be `scr/`.

## Get the code

Clone the repository:

```bash
git clone https://github.com/industrial-math/network-incomp
cd network-incomp
```

There is nothing to build or install. The solvers are plain MATLAB functions (`.m` files) in `scr/`:

```text
scr/
├── Data/
│   └── dummy
├── couplinghf.m
├── couplingm.m
├── global_netnondc_hf.m
├── global_netnondc_m.m
├── kinetic_net_non.m
└── setup_network_topology.m
```

| File | Role |
|------|------|
| `kinetic_net_non.m` | Kinetic BGK reference solver on a network |
| `global_netnondc_hf.m` | Macroscopic limit solver with half-moment coupling (`couplinghf`) |
| `global_netnondc_m.m` | Macroscopic limit solver with Maxwellian coupling (`couplingm`) |
| `couplinghf.m`, `couplingm.m` | Linear systems for the coupling conditions at the nodes |
| `setup_network_topology.m` | Built-in network examples and boundary data |
| `Data/` | Output folder for the `.mat` result files |

See the [function reference](../reference/index.md) for details on each function.

## MATLAB requirements

You need MATLAB. The repository does not state a minimum release. The code uses the following language features and functions, so your MATLAB installation must support them:

Function argument validation
:   Every function begins with an `arguments ... end` block that checks the size and type of the inputs, for example `example (1,1) double`. This block also sets the default `nv = 500` in the three solvers.

`decomposition`
:   `global_netnondc_hf` and `global_netnondc_m` factorize the system matrix of each edge once with `decomposition` and reuse it in every time step.

`fminsearch` and `optimset`
:   The two macroscopic solvers optimize the Robin parameters at each node with `fminsearch`, using options set with `optimset`.

`linsolve`
:   `couplingm` solves its linear system with `linsolve`. `couplinghf` uses `linsolve` for example 0 and the backslash operator for the other examples.

Sparse matrices
:   The edge matrices of the macroscopic solvers are built with `speye` and `spdiags`.

The solvers also build their output file names from double-quoted string literals joined with `+`, for example `"Data/min_non_mex" + example + ...`.

## Working directory: `scr/`

All three solvers write their results with `save` to a path relative to the current folder, under `Data/`:

```matlab
dataname = "Data/min_non_mex" + example + "t" + t_end + ...;
save(dataname, ...);
```

`kinetic_net_non` also writes a temporary checkpoint file into `Data/` and moves it to the final file name with `movefile`.

The folder `scr/Data/` exists in the repository; the file `scr/Data/dummy` is there so that the folder is kept. Start MATLAB in `scr/`, or change to it before you call a solver:

```matlab
cd path/to/network-incomp/scr
```

!!! warning
    Adding `scr/` to the MATLAB path is not enough. The functions are then found, but `save` still writes to `Data/` relative to the current folder. If that folder has no `Data/` subfolder, the solver runs to the end and only fails when it saves the results. See [Troubleshooting](../troubleshooting.md).

The names and contents of the files written to `Data/` are listed in [Output files](../reference/output-files.md).

## Next step

Continue with the [first run](first-run.md), which runs all three solvers on a single junction with three edges.
