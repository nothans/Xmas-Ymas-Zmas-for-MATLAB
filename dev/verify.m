function verify(outDir)
%VERIFY Headless checks for the Xmas, Ymas, Zmas app. Errors on the first failure.
%   verify(outDir) also writes the two export images to outDir. It backs up
%   myTree.m first and puts it back at the end.

arguments
    outDir (1,1) string = fullfile(tempdir, "zmas-verify")
end
here = fileparts(mfilename("fullpath"));
root = fileparts(here);
addpath(root);
if ~isfolder(outDir)
    mkdir(outDir);
end
work = fullfile(root, "myTree.m");
backup = "";
if isfile(work)
    backup = fileread(work);
end
restore = onCleanup(@() putBack(work, backup));
minus = char(8722);
pass = 0;
    function check(cond, msg)
        if ~cond
            error("verify:failed", "FAILED: %s", msg);
        end
        pass = pass + 1;
    end

%% directionName
check(directionName([1 0 0]) == "Xmas Tree", "x name");
check(directionName([0 2 0]) == "Ymas Tree", "y name, any length");
check(directionName([0 0 -1]) == minus + "Zmas Tree", "-z name");
check(directionName([1 1 0]) == "(0.71x + 0.71y)mas Tree", "diagonal name");
check(directionName([1 -2 2]) == "(0.33x " + minus + " 0.67y + 0.67z)mas Tree", "mixed signs");
check(directionName([-1 0 1]) == "(" + minus + "0.71x + 0.71z)mas Tree", "leading minus");
try
    directionName([0 0 0]);
    check(false, "zero direction must error");
catch ME
    check(ME.identifier == "zmas:zeroDirection", "zero direction id");
end

%% defaultTree: the math
p = struct("Height", 6.5, "Tiers", 5, "Ornaments", 36, "Lights", 60);
t1 = defaultTree(p);
check(isequal(t1, defaultTree(p)), "the tree is deterministic");
check(numel(t1.surfaces) == 4, "foliage, trunk, stand, star");
check(size(t1.ornaments.P, 1) == 36 && size(t1.lights.P, 1) == 60, "counts follow p");
d = diff(atan2(t1.ornaments.P(:, 3), t1.ornaments.P(:, 1)));
check(all(abs(mod(d - pi*(3 - sqrt(5)) + pi, 2*pi) - pi) < 1e-9), "ornaments step by the golden angle");
f = t1.surfaces(1);
check(min(f.Y(:)) > 0 && max(t1.surfaces(4).Y(:)) <= p.Height, "tree spans 0 to Height");
rimR = max(hypot(f.X, f.Z), [], 2);
jumps = sum(diff(rimR) > 0);   % radius only shrinks within a tier
check(jumps == p.Tiers - 1, sprintf("sawtooth gives %d tier rims (%d jumps)", p.Tiers, jumps));
t0 = defaultTree(struct("Height", 3, "Tiers", 2, "Ornaments", 0, "Lights", 0));
check(isempty(t0.ornaments.P) && isempty(t0.lights.P), "zero ornaments and lights");

%% The app
app = zmasTree(Visible="off");
fig = app.Figure;
ax = app.Axes;
T = findobj(ax, "Tag", "tree");
axisOf = @() T.Matrix(1:3, 2)';
check(isfile(work), "myTree.m created from defaultTree.m");
check(contains(fileread(work), "function tree = myTree(p)"), "working copy renamed");
check(numel(findobj(T, "Type", "surface")) == 4, "default tree drawn");

keys = ["+x" "-x" "+y" "-y" "+z" "-z" "+y" "-y"];   % includes direct flips
for k = keys
    app.dispatch("SnapAxis", k);
    settle(app);
    s = app.state();
    e = zeros(1, 3);
    e('xyz' == char(extractAfter(k, 1))) = 1 - 2*startsWith(k, "-");
    check(norm(axisOf() - e) < 1e-9, "tree axis after snap " + k);
    check(string(s.axisKey) == k && ischar(s.axisKey), "axis key " + k + " sent as char");
    check(norm(T.Matrix(1:3, 1:3)'*T.Matrix(1:3, 1:3) - eye(3)) < 1e-9, "rotation stays orthonormal");
end
check(string(app.state().name) == minus + "Ymas Tree", "name after -y");
% Shortest turns x to y to z to x would leave the tree rolled 90 degrees
% about its trunk; named axes have fixed poses, so the loop closes.
app.dispatch("SnapAxis", "+x");
settle(app);
M0 = T.Matrix;
for k = ["+y" "+z" "+x"]
    app.dispatch("SnapAxis", k);
    settle(app);
end
check(isequal(T.Matrix, M0), "x, y, z, x returns to the same pose");
app.dispatch("SetDirection", struct("az", 45, "el", 30));
settle(app);
app.dispatch("SnapAxis", "+x");
settle(app);
check(isequal(T.Matrix, M0), "a named axis gives the same pose after free steering");

cases = {0, 0, [1 0 0]; 90, 0, [0 0 1]; 180, 0, [-1 0 0]; 37, 90, [0 1 0]; -90, -90, [0 -1 0]};
for i = 1:size(cases, 1)
    app.dispatch("SetDirection", struct("az", cases{i, 1}, "el", cases{i, 2}));
    settle(app);
    check(norm(axisOf() - cases{i, 3}) < 1e-6, sprintf("az %d el %d", cases{i, 1}, cases{i, 2}));
end
s = app.state();
check(s.az == -90 && s.el == -90, "slider values kept at the pole");

% Bad panel input is reported, never thrown, and leaves the state alone.
before = app.state();
app.dispatch("SnapAxis", "w");
app.dispatch("SnapAxis", 42);
app.dispatch("SetDirection", struct("az", NaN, "el", 0));
app.dispatch("SetDirection", struct("az", "x", "el", 0));
app.dispatch("SetShape", struct("Height", 5));
app.dispatch("SetView", "isometric");
app.dispatch("SetMotion", struct("twinkle", "yes", "spin", false));
app.dispatch("Nonsense", []);
check(isequal(app.state(), before), "bad events change nothing");

% Sliders are clamped and reach myTree as p.
app.dispatch("SetShape", struct("Height", 50, "Tiers", 3.4, "Ornaments", -5, "Lights", 12));
s = app.state();
check(s.shape.Height == 8 && s.shape.Tiers == 3 && s.shape.Ornaments == 0 && s.shape.Lights == 12, "shape clamped");
check(size(findobj(ax, "Tag", "lights").Vertices, 1) == 12, "lights rebuilt from p.Lights");
app.dispatch("SetShape", struct("Height", 6.5, "Tiers", 5, "Ornaments", 36, "Lights", 60));

%% The code pane
code0 = string(app.CodeArea.Value);
status = app.CodeStatus;
check(isscalar(status) && startsWith(status.Text, "Drawn"), "status reports the drawing");
% An edit to the math shows up in the tree.
edited = replace(strjoin(code0, newline), "R  = 0.40*H;", "R  = 0.20*H;");
app.setCode(edited);
fol = findobj(T, "Type", "surface");
widths = arrayfun(@(o) max(abs(o.XData(:))), fol);
check(max(widths) <= 0.20*1.07*6.5 + 1e-9, "narrower radius drawn after Run");   % 1.07: branch tips
check(contains(fileread(work), "R  = 0.20*H;"), "Run saves myTree.m");
% Broken code: the error names the line, the last good tree stays.
nBefore = numel(findobj(T));
app.setCode(replace(edited, "N  = p.Tiers;", "N  = p.Tiers + undefinedThing;"));
check(startsWith(status.Text, "Error: Line 15") && contains(status.Text, "undefinedThing"), ...
    "runtime error names line 15: " + status.Text);
check(numel(findobj(T)) == nBefore, "last good tree kept");
app.setCode(replace(edited, "N  = p.Tiers;", "N  = p.Tiers +;"));
check(startsWith(status.Text, "Error: Line 15"), "syntax error names line 15: " + status.Text);
app.setCode("function tree = myTree(p)" + newline + "tree.surfaces = struct('X', 1, 'Y', 1, 'Z', 1);" + newline + "end");
check(contains(status.Text, "tree.surfaces(1)"), "bad output is explained: " + status.Text);
app.setCode("function tree = myTree(p)" + newline + "tree.leaves = 1;" + newline + "end");
check(contains(status.Text, "Unknown field tree.leaves"), "unknown field is explained");
% Revert restores the original.
app.revertCode();
check(isequal(string(app.CodeArea.Value), code0) && startsWith(status.Text, "Drawn"), "revert restores defaultTree");
% Saving the file from outside (the MATLAB Editor) redraws within a second or two.
pause(1.1);
txt = replace(fileread(work), "R  = 0.40*H;", "R  = 0.25*H;");
fid = fopen(work, "w"); fwrite(fid, txt); fclose(fid);
t0 = tic;
while toc(t0) < 5 && ~contains(strjoin(string(app.CodeArea.Value), newline), "0.25*H;")
    pause(0.2);
end
check(contains(strjoin(string(app.CodeArea.Value), newline), "R  = 0.25*H;"), "file watch reloads the pane");
fol = findobj(T, "Type", "surface");
check(max(arrayfun(@(o) max(abs(o.XData(:))), fol)) <= 0.25*1.07*6.5 + 1e-9, "file watch redraws the tree");
app.revertCode();

%% View, motion, clock
app.dispatch("SetTinsel", false);
check(~app.state().tinsel && strcmp(findobj(ax, "Tag", "tinsel").Visible, "off"), "tinsel off");
app.dispatch("SetTinsel", true);

app.dispatch("SetView", "3d");
settle(app);
check(all(strcmp(get(findobj(ax, "Tag", "3d"), "Visible"), "on")) && ...
    all(strcmp(get(findobj(ax, "Tag", "paper"), "Visible"), "off")), "3-D frame shown");
app.dispatch("SetView", "paper");
settle(app);
check(isequal(ax.CameraUpVector, [0 1 0]) && norm(ax.CameraPosition - [0 0 80]) < 1e-9, "paper camera reached");

% The frozen clock makes the camera glide reproducible.
app.setClock(50);
app.dispatch("SetView", "3d");
app.setClock(50.45);
app.tick();
mid = ax.CameraPosition;
check(norm(mid - [0 0 80]) > 1, "camera halfway through the glide");
app.setClock(51);
app.tick();
app.dispatch("SetView", "paper");
app.setClock(51.45);
app.tick();
app.setClock(52);
app.tick();
check(norm(ax.CameraPosition - [0 0 80]) < 1e-9, "glide lands on the paper camera");
app.setClock([]);

tmr = timerfind("Name", "ZmasTreeAnimation");
check(isscalar(tmr) && isscalar(timerfind("Name", "ZmasTreeWatch")), "one animation timer, one watch timer");
app.dispatch("SetMotion", struct("twinkle", true, "spin", true));
pause(0.6);
check(strcmp(tmr.Running, "on"), "timer running with twinkle and spin");
lights = findobj(ax, "Tag", "lights");
c0 = lights.FaceVertexCData;
pause(0.4);
check(~isequal(c0, lights.FaceVertexCData), "lights twinkle");
app.dispatch("SetMotion", struct("twinkle", false, "spin", false));
pause(0.3);
check(strcmp(tmr.Running, "off"), "timer stops when idle");
check(isequal(lights.FaceVertexCData, defaultTree(p).lights.Color), "lights full on when still");

% Frame cost with twinkle and spin on, timer stopped so it does not interfere.
app.dispatch("SetMotion", struct("twinkle", true, "spin", true));
stop(tmr);
for k = 1:5, app.tick(); drawnow; end
n = 40;
t0 = tic;
for k = 1:n
    app.tick();
    drawnow;
end
fprintf("frame cost (headless, tick + drawnow): %.1f ms\n", 1000*toc(t0)/n);
app.dispatch("SetMotion", struct("twinkle", false, "spin", false));

%% Exports
app.dispatch("SnapAxis", "+x");
settle(app);
memeFile = fullfile(outDir, "meme.png");
viewFile = fullfile(outDir, "view.png");
app.exportMeme(memeFile);
app.exportView(viewFile);
im = imread(memeFile);
fprintf("meme %d x %d px\n", size(im, 2), size(im, 1));
check(size(im, 1) > size(im, 2) && size(im, 2) > 1000, "meme is a tall three-row image");
im = imread(viewFile);
check(size(im, 2) > size(im, 1), "view card is landscape");
check(isscalar(findall(groot, "Type", "figure")), "only the app figure remains");

%% Reduced motion: twinkle off, instant snaps and views
app2 = zmasTree(Visible="off");
app2.dispatch("Ready", struct("reducedMotion", true));
check(~app2.state().motion.twinkle, "reduced motion turns twinkle off");
app2.dispatch("SnapAxis", "+z");
T2 = findobj(app2.Axes, "Tag", "tree");
check(norm(T2.Matrix(1:3, 2)' - [0 0 1]) < 1e-9, "reduced motion snaps at once");
app2.dispatch("SetView", "3d");
check(norm(app2.Axes.CameraPosition - [0 0 80]) > 1, "reduced motion changes view at once");
close(app2.Figure);

%% Cleanup paths
close(fig);
check(isempty(timerfind("Name", "ZmasTreeAnimation")) && isempty(timerfind("Name", "ZmasTreeWatch")), ...
    "timers deleted on close");
app3 = zmasTree(Visible="off");
app3.dispatch("SetMotion", struct("twinkle", true, "spin", true));
delete(app3.Figure);
check(isempty(timerfind("Name", "ZmasTreeAnimation")) && isempty(timerfind("Name", "ZmasTreeWatch")), ...
    "timers deleted with delete(fig)");

fprintf("verify: %d checks passed\n", pass);
end

function settle(app)
for k = 1:70
    app.tick();
    pause(0.02);
end
end

function putBack(work, backup)
if strlength(backup) > 0
    fid = fopen(work, "w", "n", "UTF-8");
    fwrite(fid, backup, "char");
    fclose(fid);
elseif isfile(work)
    delete(work);
end
end
