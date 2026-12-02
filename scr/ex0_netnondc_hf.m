function ex0_netnondc_hf(tau, t_end, nx_inner, nv)
arguments
    tau (1, 1) double
    t_end (1, 1) double
    nx_inner (1, 1) double
    nv (1,1) double = 500       % Default value for velocity nodes
end

% Global constants
example = 0;
delta_2 = sqrt(2*pi)/(2* (pi -2));
a = sqrt(3);
[nE, nN, N, pB, uB, rhoB] = setup_network_topology(example);

% Spatial discretization
x_L = 0;
x_R = 1;
nbc = 1; % Number of ghost cells
nx = nx_inner + 2*nbc;
dx = (x_R - x_L) / nx_inner;
inner = nbc+1 : nx_inner+nbc;

% Velocity space discretization & Maxwellian equilibrium distribution
v_min = -8;
v_max = 8;
dv = (v_max - v_min) / nv;
v = v_min + dv/2 : dv : v_max - dv/2;
M = (1/sqrt(2*pi)) * exp(-v.^2 / 2);

%% Initial and boundary conditions
p0 = ones(1, nE);
u0 = zeros(1, nE);
rho0 = ones(1, nE);

rho_i = repmat(rho0, nv,1)';
u_i = repmat(u0, nv,1)';
p_i = repmat(p0, nv,1)';

% Prepare matrices for boundary values
rho_bc_R = repmat(rhoB, nv, 1)';
rho_bc_L = repmat(rho0, nv, 1)';
u_bc_R = repmat(uB, nv, 1)';
u_bc_L = repmat(u0, nv, 1)';
p_bc_R = repmat(pB, nv, 1)';
p_bc_L = repmat(p0, nv, 1)';

% Assignment of boundary values to network edges
for iN = 1:nN
    for ie = 1:length(N{iN}.iE)
        IE = N{iN}.iE(ie);
        aD = N{iN}.ad(ie);

        if (N{iN}.sign(ie) < 0)
            if aD > 0
                rho_bc_R(IE, :) = ones(1, nv) * rho0(IE);
                u_bc_R(IE, :)   = ones(1, nv) * u0(IE);
                p_bc_R(IE, :)   = ones(1, nv) * p0(IE);
            else
                rho_bc_L(IE, :) = ones(1, nv) * rhoB(IE);
                u_bc_L(IE, :)   = ones(1, nv) * uB(IE);
                p_bc_L(IE, :)   = ones(1, nv) * pB(IE);

                rho_bc_R(IE, :) = ones(1, nv) * rho0(IE);
                u_bc_R(IE, :)   = ones(1, nv) * u0(IE);
                p_bc_R(IE, :)   = ones(1, nv) * p0(IE);
            end
        end
    end
end

% Compute kinetic distribution functions at left and right boundaries
BC_R = zeros(nE, nv);
BC_L = zeros(nE, nv);
initial = zeros(nE,nv);
for iE = 1:nE
    BC_R(iE,:) = (rho_bc_R(iE,:) + v.*u_bc_R(iE,:) + 0.5*(v.^2 - 1).*(p_bc_R(iE,:) - rho_bc_R(iE,:))) .* M;
    BC_L(iE,:) = (rho_bc_L(iE,:) + v.*u_bc_L(iE,:) + 0.5*(v.^2 - 1).*(p_bc_L(iE,:) - rho_bc_L(iE,:))) .* M;
    initial(iE , :)=(rho_i(iE,:)+v.*u_i(iE,:)+0.5*(v.^2-1.).*(p_i(iE,:)-rho_i(iE,:))).*M;
end

% Separation into positive (vp) and negative (vm) velocities
vm = v < 0;
vp = v > 0;
Vp = diag(v(vp));
Vm = diag(v(vm));

rho1 = zeros(1, nE);
u1   = zeros(1, nE);
p1   = zeros(1, nE);

% Numerical integration over velocity space
for iN = 1:nN
    for ie = 1:length(N{iN}.iE)
        IE = N{iN}.iE(ie);
        if N{iN}.sign(ie) < 0
            rho1(IE) = sum(BC_L(IE, vp)) * dv;
            u1(IE)   = sum(BC_L(IE, vp) * Vp) * dv;
            p1(IE)   = sum(BC_L(IE, vp) * Vp^2) * dv;
        else
            rho1(IE) = sum(BC_R(IE, vm)) * dv;
            u1(IE)   = sum(BC_R(IE, vm) * Vm) * dv;
            p1(IE)   = sum(BC_R(IE, vm) * Vm^2) * dv;
        end
    end
end

rhoI = zeros(nx,nE);
f = zeros(nx,nv,nE);
for iE = 1:nE
     f(:,:,iE) = ones(nx, 1) * (BC_L(iE,:) + BC_R(iE,:)) / 2;
     f(1, :,iE) = BC_L(iE, :);
     f(end, :, iE) = BC_R(iE, :);
     rhoI(:,iE) = sum(f(:, :, iE), 2) * dv;
end

% Compute boundary values at node points (coupling and half-moment approximation)
g = [rho1; u1; p1];
[p_coup, u_coup, rho_coup] = couplinghf(example, g, nE, nN, N);

pI = repmat(p_coup, nx, 1);
uI = repmat(u_coup, nx, 1);
z(:, :) = pI(:, :) - a^2 * rhoI(:, :);


for iN = 1:nN
    for ie = 1:length(N{iN}.iE)
        IE = N{iN}.iE(ie);
        aD = N{iN}.ad(ie);
        if (N{iN}.sign(ie) < 0) && (aD == 0)
            z(1, IE) = pI(1, IE) - a^2 * rho_coup(IE);
        elseif (N{iN}.sign(ie) > 0) && (aD == 0)
            z(end, IE) = pI(end, IE) - a^2 * rho_coup(IE);
        end
    end
end

%% Preparation for the diffusion equation
time_incomp = 0;
dt_incomp = dx;

root = zeros(2, nE);        % roots of inner domain (error)
kappa = zeros(nE, 2);       % transmission factors
alpha_opt = zeros(nE, nN);  % optimal alphas in Robin-Robin-condition


% Compute roots and transmission factors
for iN= 1:nN
    for ie = 1:length(N{iN}.iE)
        IE = N{iN}.iE(ie);
        u_val = uI(1, IE);
        term_sqrt = sqrt(dx^2 + 4*tau*dt_incomp + dt_incomp^2 * u_val^2);

        root(1, IE) = ((dx^2/dt_incomp + 2*tau) - (dx/dt_incomp) * term_sqrt) / (2*tau - u_val*dx);
        root(2, IE) = ((dx^2/dt_incomp + 2*tau) + (dx/dt_incomp) * term_sqrt) / (2*tau - u_val*dx);
        if N{iN}.ad(ie) ==0
            if N{iN}.sign(ie)<0
                kappa(IE, 2) = (root(2, IE) * root(1, IE)^nx - root(1, IE) * root(2, IE)^nx) / (root(1, IE)^nx - root(2, IE)^nx);
            else
                kappa(IE, 1) = (root(2, IE) * root(1, IE)^nx - root(1, IE) * root(2, IE)^nx) / (root(1, IE)^nx - root(2, IE)^nx);
            end
        end
    end
end
alpha_opt(1,1)= 2*tau*(kappa(2,1)-1)/((kappa(2,1)+1)*delta_2*dx) + uI(1,2)/delta_2 ; 
alpha_opt(2,1) = 2*tau*(kappa(1,1)- 1)/((kappa(1,1)+1)*delta_2*dx) + uI(1,1)/delta_2 ;




% Tridiagonal matrices for implicit solver (diffusion operator)
zeta = tau / dx^2;
tri = zeros(nx, nx, nE);
for IE = 1:nE
    u_val = uI(1, IE)/(dx*2);
    tri(:,:,IE) = eye(nx);
    tri(inner, inner,IE) = full(spdiags([(-zeta- u_val) (1/dt_incomp + 2 * zeta) (-zeta + u_val)], -1:1, nx_inner, nx_inner));
    tri(1+nbc, 1,IE) = -zeta - u_val; tri(end- nbc, end,IE) = -zeta + u_val;
end

for iN = 1:nN
    for ie = 1:length(N{iN}.iE)
        IE = N{iN}.iE(ie);
        u_val = uI(1, IE) / 2;
        term_alpha = alpha_opt(IE, iN) * delta_2 / 2;

        if N{iN}.sign(ie) < 0
            tri(end, end, IE)   = term_alpha - u_val - tau/dx;
            tri(end, end-1, IE) = tau/dx + term_alpha - u_val;
        else
            tri(1, 1, IE) = term_alpha + u_val - tau/dx;
            tri(1, 2, IE) = tau/dx + term_alpha + u_val;
        end
    end
end


%% Solving time-dependent diffusion equation
while (time_incomp < t_end)
    dt_incomp = dx;
    i = 0;
    z_old = z(inner, :);

    % Iterarion with Schwarz domain-decomposition
    while i < 10

        bL = zeros(nx,1); bL(inner)= z_old(:,1)/dt_incomp ; bL(end) = z(end, 1); bL(1) = (alpha_opt(1,1)*delta_2/2 - uI(1,2)/2 + tau/dx)*z(1,2) + (alpha_opt(1,1)*delta_2/2 - uI(1,2)/2 -tau/dx)*z(2,2) - 2*(uI(1,1)*pI(1,1) + uI(1,2)*pI(1,2)) + alpha_opt(1,1)*delta_2 * pI(1,1)- alpha_opt(1,1)*delta_2 * pI(1,2) + alpha_opt(1,1)*3*uI(1,1) + alpha_opt(1,1)*3*uI(1,2);
        bR = zeros(nx,1);  bR(inner)= z_old(:,2)/dt_incomp ; bR(end) = z(end, 2); bR(1) = (alpha_opt(2,1)*delta_2/2 - uI(1,1)/2 + tau/dx)*z(1,1) + (alpha_opt(2,1)*delta_2/2 - uI(1,1)/2 -tau/dx)*z(2,1) - 2*(uI(1,1)*pI(1,1) + uI(1,2)*pI(1,2)) - alpha_opt(2,1)*delta_2 * pI(1,1) + alpha_opt(2,1)*delta_2 * pI(1,2) - alpha_opt(2,1)*3*uI(1,1) - alpha_opt(2,1)*3*uI(1,2);
        z(:,1) = linsolve(tri(:,:,1), bL);
        z(:,2) = linsolve(tri(:,:,2), bR);
        i = i + 1;
    end

    % Density update
    rhoI = (pI - z) / a^2;
    time_incomp = time_incomp + dt_incomp;

    fprintf('Time: %f\n', time_incomp);
    %disp((z(1,:) + z(2,:)) / 2);
    %disp((z(end,:) + z(end-1,:)) / 2);
end
dataname = "Data/non_hfex0"+ "t" + t_end +"tau" + tau+ "nx" + nx_inner+ "nv" + nv + ".mat";
save(dataname, "example", "tau", "t_end", "nx_inner", "nv", "rhoI", "uI", "pI", "z", "rhoB", "uB", "pB");
end

