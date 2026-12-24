function tree = defaultTree(p)
%DEFAULTTREE A Christmas tree made of equations.
%   Edit, then press Run (or save in the Editor) to redraw.
%   Build the tree standing up the +y axis; the app turns it.
%
%   p (from the panel sliders): Height, Tiers, Ornaments, Lights
%
%   Return any of these fields:
%     tree.surfaces   X, Y, Z, Color (1x3 or MxNx3), Shine (0-1)
%     tree.ornaments  P (n-by-3 centers), Color, Radius
%     tree.lights     P (n-by-3), Color
%     tree.tinsel     m-by-3 points along a curve

H  = p.Height;
N  = p.Tiers;
y0 = 0.15*H;           % lowest branches
yT = 0.88*H;           % foliage tip
R  = 0.40*H;           % radius at the lowest branches

%% Foliage: a cone with sawtooth tiers
%   h in [0,1] runs up the foliage, theta around the trunk
%   cone    E(h) = 1 - h
%   tiers   s(h) = mod(N*h, 1)   0 at a tier's rim, 1 at its top
%   radius  r = R*E*(1 - 0.38*s)*(1 + 0.07*(1-s)^2*cos(11*theta))
%   droop   each rim hangs 0.3/N of the height below its tier
h = linspace(0, 1, 361)';
theta = linspace(0, 2*pi, 181);
s = mod(N*h, 1);
tips = 1 + 0.07*(1 - s).^2.*cos(11*theta + 2*floor(N*h));
r = R*(1 - h).*(1 - 0.38*s).*tips;
y = y0 + (yT - y0)*(h - 0.3/N*(1 - s).^3);
X = r.*cos(theta);
Z = r.*sin(theta);
Y = repmat(y, 1, numel(theta));

% Shading: lighter toward the branch tips, with a fine ripple
dark = [0.05 0.22 0.10];
tip  = [0.20 0.52 0.21];
t = (1 - s).^1.5.*(0.8 + 0.2*sin(47*theta).*sin(91*h));
C = reshape(dark, 1, 1, 3) + reshape(tip - dark, 1, 1, 3).*t;
tree.surfaces = struct("X", X, "Y", Y, "Z", Z, ...
    "Color", C, "Shine", 0.05);

%% Trunk and stand: cylinders
[cx, cz, cy] = cylinder(0.035*H, 24);
tree.surfaces(end+1) = struct("X", cx, ...
    "Y", 0.05*H + cy*(y0 - 0.02*H), "Z", cz, ...
    "Color", [0.36 0.22 0.12], "Shine", 0.1);
[sx, sz, sy] = cylinder([0.105 0.085]*H, 40);
tree.surfaces(end+1) = struct("X", sx, "Y", 0.065*H*sy, ...
    "Z", sz, "Color", [0.58 0.07 0.10], "Shine", 0.2);

%% Star: a five-point polygon, raised into a faceted solid
%   rho alternates outer and inner radius every 36 degrees
phi = pi/2 + (0:10)*pi/5;
rho = 0.075*H*ones(1, 11);
rho(2:2:end) = 0.42*rho(2:2:end);
w = [-1; 0; 1];        % back point, outline, front point
yStar = yT + 0.04*H;   % star top at 0.995*H
tree.surfaces(end+1) = struct( ...
    "X", (1 - abs(w)).*rho.*cos(phi), ...
    "Y", yStar + (1 - abs(w)).*rho.*sin(phi), ...
    "Z", 0.03*H*w.*ones(1, 11), ...
    "Color", [0.98 0.76 0.16], "Shine", 0.6);

%% Ornaments: a golden-angle spiral, like sunflower seeds
%   theta_n = n*pi*(3 - sqrt(5))     (137.5 degrees)
%   heights spaced to cover the cone's surface evenly
n = (1:p.Ornaments)';
golden = pi*(3 - sqrt(5));
hn = 1 - sqrt(1 - 0.9*(n - 0.5)/max(1, p.Ornaments));
tn = n*golden;
sn = mod(N*hn, 1);
rn = R*(1 - hn).*(1 - 0.38*sn) + 0.02*H;
yn = y0 + (yT - y0)*(hn - 0.3/N*(1 - sn).^3) - 0.02*H;
baubles = [0.82 0.08 0.12; 0.93 0.70 0.16; 0.86 0.88 0.91];
tree.ornaments = struct("P", [rn.*cos(tn), yn, rn.*sin(tn)], ...
    "Color", baubles(mod(n - 1, 3) + 1, :), ...
    "Radius", 0.028*H);

%% Lights: a conical helix that follows the tiers
%   theta = 2*pi*7*u,  h = 0.03 + 0.9*u,  u in [0,1]
u = ((1:p.Lights)' - 0.5)/max(1, p.Lights);
hl = 0.03 + 0.9*u;
sl = mod(N*hl, 1);
rl = R*(1 - hl).*(1 - 0.38*sl) + 0.012*H;
tl = 2*pi*7*u;
bulbs = [1 0.90 0.60; 1 0.66 0.20; 1 0.32 0.26; 0.48 0.68 1];
tree.lights = struct( ...
    "P", [rl.*cos(tl), y0 + (yT - y0)*hl, rl.*sin(tl)], ...
    "Color", bulbs(mod((1:p.Lights)' - 1, 4) + 1, :));

%% Tinsel: a second helix, 4.5 turns, half a turn out of phase
v = linspace(0, 1, 600)';
hv = 0.04 + 0.86*v;
sv = mod(N*hv, 1);
rv = R*(1 - hv).*(1 - 0.38*sv) + 0.01*H;
tv = 2*pi*4.5*v + pi;
yv = y0 + (yT - y0)*hv - 0.02*H*sin(9*tv);
tree.tinsel = [rv.*cos(tv), yv, rv.*sin(tv)];
end
