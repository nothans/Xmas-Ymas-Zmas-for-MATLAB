function app = zmasTree(options)
%ZMASTREE Steer a mathematical Christmas tree along x, y, z, or any direction.
%   zmasTree opens the app. The tree is the MATLAB function myTree.m, shown
%   in the code pane on the right: a cone with sawtooth tiers, ornaments on
%   a golden-angle spiral, lights on a conical helix. Edit the code and
%   press Run, or edit myTree.m in the MATLAB Editor and save; the tree
%   redraws either way. Revert restores the original from defaultTree.m.
%
%   The panel on the left points the tree along +x (Xmas Tree), +y (Ymas
%   Tree), +z (Zmas Tree), their negatives, or any direction set by
%   azimuth and elevation. Its Tree sliders are the parameters p that
%   myTree receives. Export PNG saves the current view as a captioned
%   card; Export meme saves the Xmas, Ymas, Zmas triptych of this tree.
%
%   app = zmasTree(Visible="off") builds the app without showing it and
%   returns handles plus hooks that scripts and tests use:
%     app.Figure, app.HTML, app.Axes, app.CodeArea, app.CodeStatus
%     app.dispatch(name, data)   run a panel event, as the HTML sends it
%     app.tick()                 advance the animation by one frame
%     app.state()                current direction, shape, motion, view
%     app.setCode(text)          put text in the code pane and run it
%     app.revertCode()           restore myTree.m from defaultTree.m
%     app.setClock(t)            freeze the animation clock at t seconds
%                                ([] returns to real time)
%     app.exportView(file)       write the current view card to file
%     app.exportMeme(file)       write the triptych to file
%
%   See also defaultTree, directionName.

arguments
    options.Visible (1,1) matlab.lang.OnOffSwitchState = "on"
end

here = fileparts(mfilename("fullpath"));
templateFile = fullfile(here, "defaultTree.m");
workFile = fullfile(here, "myTree.m");
if ~isfile(workFile)
    writeWorkFile(templateFile, workFile);
end

L = 8;                           % half-width of the graph paper, in grid squares
shape = struct("Height", 6.5, "Tiers", 5, "Ornaments", 36, "Lights", 60);
tinsel = true;
motion = struct("twinkle", true, "spin", false);
viewMode = "paper";
R = eye(3);                      % orientation: local +y (the trunk axis) maps to R(:,2)
target = [0 1 0];
az = 0;
el = 90;
tween = [];
camTween = [];
spin = 0;
reducedMotion = false;
clock0 = tic;
frozen = [];
tPrev = 0;
geom = [];
lightsPatch = gobjects(0);
tinselLine = gobjects(0);
lastStamp = NaN;

%% Figure: panel, axes, code pane
fig = uifigure("Name", "Xmas, Ymas, Zmas", "Position", [40 40 1600 820], ...
    "Color", "w", "Visible", options.Visible);
try
    fig.Theme = "light";         % the graph-paper look is light by design (R2025a+)
catch
end
layout = uigridlayout(fig, [1 3], "ColumnWidth", {330, "1x", 520}, "RowHeight", {"1x"}, ...
    "Padding", [0 0 0 0], "ColumnSpacing", 0, "BackgroundColor", "w");
html = uihtml(layout);
html.Layout.Column = 1;
ax = uiaxes(layout);
ax.Layout.Column = 2;

paneColor = [0.965 0.965 0.965];
pane = uigridlayout(layout, [3 1], "RowHeight", {30, "1x", "fit"}, ...
    "Padding", [14 14 14 12], "RowSpacing", 8, "BackgroundColor", paneColor);
pane.Layout.Column = 3;
bar = uigridlayout(pane, [1 4], "ColumnWidth", {"1x", 64, 70, 116}, "RowHeight", {30}, ...
    "Padding", [0 0 0 0], "ColumnSpacing", 6, "BackgroundColor", paneColor);
uilabel(bar, "Text", "myTree.m", "FontName", "Segoe UI", "FontSize", 14, ...
    "FontWeight", "bold", "FontColor", [0.07 0.07 0.07]);
uibutton(bar, "Text", "Run", "FontWeight", "bold", "BackgroundColor", [0.07 0.07 0.07], ...
    "FontColor", [1 1 1], "Tooltip", "Save the code to myTree.m and draw the tree", ...
    "ButtonPushedFcn", @(~, ~) runCode());
uibutton(bar, "Text", "Revert", "Tooltip", "Restore the original tree from defaultTree.m", ...
    "ButtonPushedFcn", @(~, ~) confirmRevert());
uibutton(bar, "Text", "Open in Editor", "Tooltip", "Edit myTree.m in the MATLAB Editor; saving redraws the tree", ...
    "ButtonPushedFcn", @(~, ~) edit(workFile));
codeArea = uitextarea(pane, "Value", readlines(workFile), "FontName", "Consolas", "FontSize", 12);
try
    codeArea.WordWrap = "off";
catch
end
codeStatus = uilabel(pane, "Text", "", "WordWrap", "on", "FontName", "Segoe UI", ...
    "FontColor", [0.29 0.29 0.29]);

tmr = timer("Name", "ZmasTreeAnimation", "ExecutionMode", "fixedSpacing", ...
    "Period", 0.04, "BusyMode", "drop", "TimerFcn", @(~, ~) tick());
watch = timer("Name", "ZmasTreeWatch", "ExecutionMode", "fixedSpacing", ...
    "Period", 1, "BusyMode", "drop", "TimerFcn", @(~, ~) checkFile());
fig.DeleteFcn = @(~, ~) deleteTimers();   % runs on close and on delete(fig)

setupAxes(ax);
T = hgtransform(ax, "Tag", "tree");
drawFrame(ax);
applyCamera(ax, viewMode);
setFrameMode(ax, viewMode);
lastStamp = fileStamp(workFile);
drawTree();
start(watch);

% Orbit with y up. The built-in rotate interaction assumes z up, so the
% app handles the drag itself and keeps only scroll-to-zoom.
ax.Interactions = zoomInteraction;
ax.Toolbar.Visible = "off";
dragFrom = [];
fig.WindowButtonDownFcn = @(~, ~) startOrbit();
fig.WindowButtonMotionFcn = @(~, ~) orbit();
fig.WindowButtonUpFcn = @(~, ~) stopOrbit();

html.HTMLEventReceivedFcn = @onHtmlEvent;
html.HTMLSource = fullfile(here, "zmasTree.html");

app = struct("Figure", fig, "HTML", html, "Axes", ax, "CodeArea", codeArea, "CodeStatus", codeStatus, ...
    "dispatch", @dispatch, "tick", @tick, "state", @getState, ...
    "setCode", @setCode, "revertCode", @revertCode, "setClock", @setClock, ...
    "exportView", @exportView, "exportMeme", @exportMeme);

%% Events from the panel
    function onHtmlEvent(~, evt)
        dispatch(string(evt.HTMLEventName), evt.HTMLEventData);
    end

    function dispatch(name, data)
        try
            switch name
                case "Ready"
                    if isstruct(data) && isfield(data, "reducedMotion") && flag(data.reducedMotion)
                        reducedMotion = true;
                        motion.twinkle = false;
                        refreshLights();
                    end
                    pushState(true);
                    ensureTimer();

                case "SnapAxis"
                    keys = ["+x" "-x" "+y" "-y" "+z" "-z"];
                    key = string(data);
                    if ~isscalar(key) || ~any(key == keys)
                        error("zmas:badAxis", "Unknown axis.");
                    end
                    % Each named axis has one pose, so the Xmas Tree always
                    % looks the same however the tree got there.
                    setPose(axisPose(key), 0.9);
                    pushState(true);

                case "SetDirection"
                    a = number(data, "az", -180, 180);
                    b = number(data, "el", -90, 90);
                    setTarget([cosd(b)*cosd(a), sind(b), cosd(b)*sind(a)], 0.22);
                    az = a;                      % keep the slider value even at the poles
                    pushState(false);

                case "SetShape"
                    % Validate every field before changing anything.
                    next = shape;
                    next.Height = number(data, "Height", 3, 8);
                    next.Tiers = round(number(data, "Tiers", 2, 8));
                    next.Ornaments = round(number(data, "Ornaments", 0, 120));
                    next.Lights = round(number(data, "Lights", 0, 200));
                    shape = next;
                    drawTree();
                    pushState(false);

                case "SetTinsel"
                    tinsel = flag(data);
                    if ~isempty(tinselLine) && isvalid(tinselLine)
                        tinselLine.Visible = tinsel;
                    end
                    pushState(false);

                case "SetMotion"
                    motion = struct("twinkle", flag(field(data, "twinkle")), ...
                        "spin", flag(field(data, "spin")));
                    refreshLights();
                    ensureTimer();
                    pushState(false);

                case "SetView"
                    mode = string(data);
                    if ~isscalar(mode) || ~any(mode == ["paper" "3d"])
                        error("zmas:badView", "Unknown view.");
                    end
                    viewMode = mode;
                    moveCamera(mode);
                    pushState(false);

                case "ExportImage"
                    kind = string(data);
                    if ~isscalar(kind) || ~any(kind == ["view" "meme"])
                        error("zmas:badExport", "Unknown export.");
                    end
                    exportDialog(kind);

                otherwise
                    error("zmas:badEvent", "Unknown event %s.", name);
            end
        catch ME
            fprintf(2, "zmasTree: %s\n", ME.message);
            sendStatus(ME.message, "error");
        end
    end

    function exportDialog(kind)
        if kind == "meme"
            suggested = "xmas-ymas-zmas.png";
        else
            suggested = "zmas-tree.png";
        end
        [file, folder] = uiputfile({'*.png', 'PNG image (*.png)'}, "Export image", suggested);
        figure(fig);
        if isequal(file, 0)
            send("ExportDone", struct("file", '', "cancelled", true));
            return
        end
        out = fullfile(folder, file);
        try
            if kind == "meme"
                exportMeme(out);
            else
                exportView(out);
            end
            send("ExportDone", struct("file", char(file), "cancelled", false));
            sendStatus("Saved " + string(file), "ok");
        catch ME
            send("ExportDone", struct("file", '', "cancelled", true));
            sendStatus("Export failed: " + ME.message, "error");
        end
    end

%% The tree code
    function runCode()
        try
            writelines(string(codeArea.Value), workFile);
            lastStamp = fileStamp(workFile);
            drawTree();
        catch ME
            setCodeStatus("Could not save myTree.m: " + ME.message, "error");
        end
    end

    function setCode(text)
        codeArea.Value = splitlines(string(text));
        runCode();
    end

    function confirmRevert()
        uiconfirm(fig, "Replace myTree.m with the original tree from defaultTree.m? " + ...
            "Your changes to myTree.m are lost.", "Revert myTree.m", ...
            "Options", ["Revert", "Cancel"], "DefaultOption", 2, "CancelOption", 2, ...
            "CloseFcn", @(~, e) revertIf(e.SelectedOption));
    end

    function revertIf(choice)
        if choice == "Revert"
            revertCode();
        end
    end

    function revertCode()
        writeWorkFile(templateFile, workFile);
        codeArea.Value = readlines(workFile);
        lastStamp = fileStamp(workFile);
        drawTree();
    end

    function checkFile()
        % Redraw when myTree.m changes on disk, for example after a save in the Editor.
        try
            if ~isvalid(fig)
                return
            end
            stamp = fileStamp(workFile);
            if isequaln(stamp, lastStamp)
                return
            end
            lastStamp = stamp;
            if isnan(stamp)
                setCodeStatus("myTree.m is missing. Revert restores it.", "error");
                return
            end
            codeArea.Value = readlines(workFile);
            drawTree();
        catch ME
            fprintf(2, "zmasTree file watch: %s\n", ME.message);
        end
    end

    function setCodeStatus(text, kind)
        if kind == "error"
            codeStatus.FontColor = [0.69 0.08 0.12];
            codeStatus.Text = "Error: " + text;
        else
            codeStatus.FontColor = [0.29 0.29 0.29];
            codeStatus.Text = text;
        end
    end

%% Camera orbit
    function startOrbit()
        p = fig.CurrentPoint;
        box = getpixelposition(ax, true);
        if p(1) >= box(1) && p(1) <= box(1) + box(3) && p(2) >= box(2) && p(2) <= box(2) + box(4)
            dragFrom = p;
            camTween = [];                       % the hand takes over from any glide
        end
    end

    function orbit()
        if isempty(dragFrom)
            return
        end
        p = fig.CurrentPoint;
        delta = p - dragFrom;
        dragFrom = p;
        orbitCamera(ax, -0.45*delta(1), -0.45*delta(2));
    end

    function stopOrbit()
        dragFrom = [];
    end

%% Orientation, camera, and animation
    function t = clockNow()
        if isempty(frozen)
            t = toc(clock0);
        else
            t = frozen;
        end
    end

    function setClock(t)
        frozen = t;
    end

    function setTarget(d, duration)
        if ~all(isfinite(d)) || norm(d) < 1e-9
            error("zmas:badDirection", "Direction must be a finite, nonzero vector.");
        end
        % Free steering: the shortest turn that points the trunk along d.
        d = d/norm(d);
        d0 = (R*[0; 1; 0])';
        k = cross(d0, d);
        s = norm(k);
        angle = atan2(s, dot(d0, d));
        if s < 1e-9                          % pointing the opposite way: tip over sideways
            k = cross(d0, [0 0 1]);
            if norm(k) < 1e-6
                k = cross(d0, [1 0 0]);
            end
        end
        setPose(orthonormal(axisAngle(k/norm(k), angle)*R), duration);
    end

    function setPose(goal, duration)
        % Turn the tree to the orientation goal along the single rotation
        % that takes the current orientation there.
        d = goal(:, 2)';
        target = d;
        el = asind(max(-1, min(1, d(2))));
        if abs(d(2)) < 1 - 5e-5
            az = atan2d(d(3), d(1));
        end
        [k, angle] = rotationOf(goal*R');
        if angle < 1e-9 || reducedMotion || duration == 0
            R = goal;
            tween = [];
            applyTransform();
            return
        end
        tween = struct("R0", R, "axis", k, "angle", angle, "goal", goal, ...
            "t0", clockNow(), "duration", duration);
        ensureTimer();
    end

    function moveCamera(mode)
        to = cameraFor(mode);
        if reducedMotion
            setCamera(ax, to);
            setFrameMode(ax, mode);
            camTween = [];
            return
        end
        from = struct("pos", ax.CameraPosition, "tgt", ax.CameraTarget, "va", ax.CameraViewAngle);
        camTween = struct("from", from, "to", to, "t0", clockNow(), "duration", 0.9, ...
            "mode", mode, "switched", false);
        ensureTimer();
    end

    function stepCamera(tNow)
        c = camTween;
        u = min(1, (tNow - c.t0)/c.duration);
        if u < 0.5                                  % ease in and out
            e = 4*u^3;
        else
            e = 1 - (2 - 2*u)^3/2;
        end
        tgt = c.from.tgt + e*(c.to.tgt - c.from.tgt);
        v0 = c.from.pos - c.from.tgt;
        v1 = c.to.pos - c.to.tgt;
        dirv = (1 - e)*v0/norm(v0) + e*v1/norm(v1);
        dist = (1 - e)*norm(v0) + e*norm(v1);
        cam = struct("pos", tgt + dist*dirv/norm(dirv), "tgt", tgt, ...
            "va", c.from.va + e*(c.to.va - c.from.va));
        setCamera(ax, cam);
        if ~c.switched && e >= 0.5
            setFrameMode(ax, c.mode);
            camTween.switched = true;
        end
        if u >= 1
            camTween = [];
        end
    end

    function tick()
        try
            if ~isvalid(fig)
                return
            end
            tNow = clockNow();
            dt = max(0, min(0.1, tNow - tPrev));
            tPrev = tNow;
            if ~isempty(tween)
                u = min(1, (tNow - tween.t0)/tween.duration);
                eased = 1 - (1 - u)^4;
                R = axisAngle(tween.axis, eased*tween.angle)*tween.R0;
                if u >= 1
                    R = tween.goal;                  % land exactly, no drift
                    tween = [];
                end
            end
            if ~isempty(camTween)
                stepCamera(tNow);
            end
            if motion.spin
                spin = mod(spin + 0.9*dt, 2*pi);
            end
            applyTransform();
            if motion.twinkle
                refreshLights(tNow);
            end
            if ~needsTimer() && strcmp(tmr.Running, "on")
                stop(tmr);
            end
            drawnow limitrate
        catch ME
            where = "";
            if ~isempty(ME.stack)
                where = sprintf(" (%s line %d)", ME.stack(1).name, ME.stack(1).line);
            end
            fprintf(2, "zmasTree animation: %s%s\n", ME.message, where);
            if isvalid(tmr)
                stop(tmr);
            end
        end
    end

    function tf = hasLights()
        tf = ~isempty(geom) && ~isempty(geom.lights.P);
    end

    function tf = needsTimer()
        tf = ~isempty(tween) || ~isempty(camTween) || motion.spin || ...
            (motion.twinkle && hasLights());
    end

    function ensureTimer()
        if needsTimer() && isvalid(tmr) && strcmp(tmr.Running, "off")
            tPrev = clockNow();
            start(tmr);
        end
    end

    function applyTransform()
        T.Matrix = blkdiag(R*rotY(spin), 1);
    end

    function refreshLights(t)
        if ~hasLights() || isempty(lightsPatch) || ~isvalid(lightsPatch)
            return
        end
        base = geom.lights.Color;
        if motion.twinkle
            if nargin < 1
                t = clockNow();
            end
            b = (0.5 + 0.5*sin(2*pi*geom.lights.Rate*t + geom.lights.Phase)).^2;
            lightsPatch.FaceVertexCData = base.*(0.45 + 0.55*b);
        else
            lightsPatch.FaceVertexCData = base;
        end
    end

%% Scene
    function drawTree()
        % Run myTree.m with the slider values; on any error keep the last tree.
        try
            clear("myTree");                     % pick up edits made in the same second
            found = which("myTree");
            if ~strcmpi(found, workFile)
                error("zmas:path", "MATLAB finds %s instead of %s. Add the app folder to the path.", ...
                    found, workFile);
            end
            p = shape;
            raw = myTree(p);
            next = normalizeTree(raw);
        catch ME
            setCodeStatus(codeMessage(ME, workFile), "error");
            sendStatus("myTree.m has an error. See the code pane.", "error");
            return
        end
        delete(T.Children);
        geom = next;
        for k = 1:numel(geom.surfaces)
            s = geom.surfaces(k);
            look = {"Parent", T, "EdgeColor", "none", "FaceLighting", "gouraud", ...
                "AmbientStrength", 0.55, "DiffuseStrength", 0.7, ...
                "SpecularStrength", 0.05 + 0.85*s.Shine, "SpecularExponent", 10 + 20*s.Shine, ...
                "BackFaceLighting", "reverselit"};
            if isequal(size(s.Color), [1 3])
                surface(s.X, s.Y, s.Z, "FaceColor", s.Color, look{:});
            else
                surface(s.X, s.Y, s.Z, s.Color, "FaceColor", "interp", look{:});
            end
        end
        o = geom.ornaments;
        if ~isempty(o.P)
            [V, F, C] = ornamentMesh(o);
            patch("Parent", T, "Vertices", V, "Faces", F, "FaceVertexCData", C, ...
                "FaceColor", "interp", "EdgeColor", "none", "FaceLighting", "gouraud", ...
                "AmbientStrength", 0.6, "DiffuseStrength", 0.7, "SpecularStrength", 0.9, ...
                "SpecularExponent", 18, "SpecularColorReflectance", 0.5);
        end
        tinselLine = gobjects(0);
        if ~isempty(geom.tinsel)
            tinselLine = line(geom.tinsel(:, 1), geom.tinsel(:, 2), geom.tinsel(:, 3), ...
                "Parent", T, "Tag", "tinsel", "Color", [0.88 0.70 0.24], "LineWidth", 1.6, ...
                "Visible", tinsel);
        end
        n = size(geom.lights.P, 1);
        lightsPatch = patch("Parent", T, "Tag", "lights", "Vertices", geom.lights.P, ...
            "Faces", (1:n)', "FaceVertexCData", geom.lights.Color, "FaceColor", "none", ...
            "EdgeColor", "none", "Marker", "o", "MarkerSize", 4.5, ...
            "MarkerFaceColor", "flat", "MarkerEdgeColor", "none");
        refreshLights();
        applyTransform();
        ensureTimer();
        setCodeStatus(sprintf("Drawn: %d surfaces, %d ornaments, %d lights.", ...
            numel(geom.surfaces), size(o.P, 1), n), "ok");
    end

    function setupAxes(a)
        hold(a, "on");
        axis(a, "off");
        a.Projection = "orthographic";
        a.DataAspectRatio = [1 1 1];
        a.Clipping = "off";
        a.Color = "w";
        lim = [-L - 1.6, L + 1.6];
        a.XLim = lim;
        a.YLim = lim;
        a.ZLim = lim;
        light(a, "Style", "infinite", "Position", [0.6 1.0 1.5]);
        light(a, "Style", "infinite", "Position", [-1.2 0.2 0.5], "Color", [0.45 0.45 0.5]);
    end

    function drawFrame(a)
        paper = [0.83 0.83 0.83];
        edge = [0.62 0.62 0.62];
        ink = [0.07 0.07 0.07];
        g = -L:L;
        % Graph paper on the back plane z = -L, for the flat views.
        [xs, ys] = gridLines(g, g);
        line(a, xs, ys, -L*ones(size(xs)), "Color", paper, "LineWidth", 0.75, "Tag", "paper");
        line(a, L*[-1 1 1 -1 -1], L*[-1 -1 1 1 -1], -L*ones(1, 5), "Color", edge, "Tag", "paper");
        % The 3-D frame: a cube on the positive x and y half-axes, behind the
        % origin in z, with graph paper on its three back faces.
        p = 0:L;
        [u, v] = gridLines(p, p);
        line(a, u, v, -L*ones(size(u)), "Color", paper, "LineWidth", 0.75, "Tag", "3d");          % back wall
        line(a, zeros(size(u)), u, -v, "Color", paper, "LineWidth", 0.75, "Tag", "3d");           % left wall
        line(a, u, zeros(size(u)), -v, "Color", paper, "LineWidth", 0.75, "Tag", "3d");           % floor
        c = [0 0 0; L 0 0; L L 0; 0 L 0; 0 0 -L; L 0 -L; L L -L; 0 L -L];
        e = [1 2; 2 3; 3 4; 4 1; 5 6; 6 7; 7 8; 8 5; 1 5; 2 6; 3 7; 4 8];
        ex = [c(e(:, 1), 1) c(e(:, 2), 1) nan(12, 1)]';
        ey = [c(e(:, 1), 2) c(e(:, 2), 2) nan(12, 1)]';
        ez = [c(e(:, 1), 3) c(e(:, 2), 3) nan(12, 1)]';
        line(a, ex(:), ey(:), ez(:), "Color", edge, "Tag", "3d");
        % Coordinate axes with arrowheads. Flat views show the full x and y
        % axes; the 3-D view, like the meme, shows the positive half-axes
        % running out of the cube's corner.
        reach = L + 0.9;
        line(a, [-reach reach], [0 0], [0 0], "Color", ink, "LineWidth", 1.3, "Tag", "paper");
        line(a, [0 0], [-reach reach], [0 0], "Color", ink, "LineWidth", 1.3, "Tag", "paper");
        line(a, [0 reach NaN 0 0 NaN 0 0], [0 0 NaN 0 reach NaN 0 0], [0 0 NaN 0 0 NaN 0 reach], ...
            "Color", ink, "LineWidth", 1.3, "Tag", "3d");
        arrowhead(a, [reach 0 0], [1 0 0], "both");
        arrowhead(a, [0 reach 0], [0 1 0], "both");
        arrowhead(a, [0 0 reach], [0 0 1], "3d");
        arrowhead(a, [-reach 0 0], [-1 0 0], "paper");
        arrowhead(a, [0 -reach 0], [0 -1 0], "paper");
        label = {"FontSize", 15, "Color", ink, "FontName", "Segoe UI"};
        text(a, reach + 0.5, 0, 0, "x", label{:}, "VerticalAlignment", "middle", "Tag", "both");
        text(a, 0.45, reach + 0.3, 0, "y", label{:}, "VerticalAlignment", "middle", "Tag", "both");
        text(a, 0.45, 0, reach + 0.5, "z", label{:}, "VerticalAlignment", "middle", "Tag", "3d");
    end

    function deleteTimers()
        for t = [tmr watch]
            try
                if isvalid(t)
                    stop(t);
                    delete(t);
                end
            catch
            end
        end
    end

%% State back to the panel
    function st = getState()
        % Text goes out as char: uihtml turns a MATLAB string inside a
        % struct into a one-element JavaScript array.
        st = struct("name", char(directionName(target)), "d", round(target, 2) + 0, ...
            "az", round(az), "el", round(el), "axisKey", char(axisKey(target)), ...
            "shape", shape, "tinsel", tinsel, "motion", motion, "view", char(viewMode), ...
            "reducedMotion", reducedMotion);
    end

    function pushState(syncSliders)
        st = getState();
        st.syncSliders = syncSliders;
        send("State", st);
    end

    function sendStatus(text, kind)
        send("Status", struct("text", char(text), "kind", char(kind)));
    end

    function send(name, data)
        if isvalid(html)
            sendEventToHTMLSource(html, name, data);
        end
    end

%% Export
    function exportView(file)
        rows = struct("name", directionName(target), "R", R, "mode", "current", "spin", spin);
        writeCard(file, rows);
    end

    function exportMeme(file)
        rows = struct("name", {"Xmas Tree", "Ymas Tree", "Zmas Tree"}, ...
            "R", {axisPose("+x"), axisPose("+y"), axisPose("+z")}, ...
            "mode", {"paper", "paper", "3d"}, "spin", 0);   % star face-on, as in the meme
        writeCard(file, rows);
    end

    function writeCard(file, rows)
        n = numel(rows);
        rowH = 400;
        f = figure("Visible", "off", "Color", "w", "Units", "pixels", ...
            "Position", [0 0 1000 rowH*n]);
        cleanup = onCleanup(@() delete(f));
        for i = 1:n
            bottom = (n - i)/n;
            h = 1/n;
            tax = axes(f, "Units", "normalized", "Position", [0 bottom 0.42 h], ...
                "Visible", "off", "XLim", [0 1], "YLim", [0 1]);
            fontSize = 30;
            if strlength(rows(i).name) > 12
                fontSize = 17;
            end
            text(tax, 0.12, 0.5, rows(i).name, "FontSize", fontSize, "FontWeight", "bold", ...
                "FontName", "Segoe UI", "Color", [0.05 0.05 0.05], "Interpreter", "none");
            sax = axes(f, "Units", "normalized", "Position", [0.40 bottom + 0.02*h 0.58 0.96*h]);
            setupCopy(sax);
            copyobj(ax.Children, sax);
            mode = rows(i).mode;
            if mode == "current"
                set(sax, "CameraPosition", ax.CameraPosition, "CameraTarget", ax.CameraTarget, ...
                    "CameraUpVector", ax.CameraUpVector, "CameraViewAngle", ax.CameraViewAngle);
                mode = viewMode;
            else
                applyCamera(sax, mode);
            end
            setFrameMode(sax, mode);
            tree = findobj(sax, "Tag", "tree");
            tree.Matrix = blkdiag(rows(i).R*rotY(rows(i).spin), 1);
            bulbs = findobj(sax, "Tag", "lights");      % a still image shows every bulb lit
            if ~isempty(bulbs) && hasLights()
                bulbs.FaceVertexCData = geom.lights.Color;
            end
            if i < n
                annotation(f, "line", [0 1], [bottom bottom], "Color", "k", "LineWidth", 1.5);
            end
        end
        % Keep the whole card, margins included; Padding needs R2025a or later.
        try
            exportgraphics(f, file, "Resolution", 144, "BackgroundColor", "white", "Padding", "figure");
        catch
            exportgraphics(f, file, "Resolution", 144, "BackgroundColor", "white");
        end
    end

    function setupCopy(a)
        hold(a, "on");
        axis(a, "off");
        a.Projection = "orthographic";
        a.DataAspectRatio = [1 1 1];
        a.Clipping = "off";
        a.XLim = ax.XLim;
        a.YLim = ax.YLim;
        a.ZLim = ax.ZLim;
    end

    function cam = cameraFor(mode)
        if mode == "paper"
            cam = struct("pos", [0 0 80], "tgt", [0 0 0], "va", 2*atand((L + 1.8)/80));
        else
            % Centered on the cube, the axes and the tree in all six axis
            % orientations (worked out from their projected extents).
            tgt = [0.18*L 0.14*L -0.25*L];
            dirv = [0.9 0.62 1];
            cam = struct("pos", tgt + 80*dirv/norm(dirv), "tgt", tgt, "va", 2*atand(1.2*L/80));
        end
    end

    function applyCamera(a, mode)
        setCamera(a, cameraFor(mode));
    end
end

%% Local functions
function tree = normalizeTree(raw)
% Check what myTree returned and fill in defaults, with errors a reader can act on.
if ~isstruct(raw) || ~isscalar(raw)
    error("zmas:tree", "myTree must return a struct (got %s).", class(raw));
end
known = ["surfaces" "ornaments" "lights" "tinsel"];
extra = setdiff(string(fieldnames(raw))', known);
if ~isempty(extra)
    error("zmas:tree", "Unknown field tree.%s. Use %s.", extra(1), strjoin("tree." + known, ", "));
end

tree.surfaces = struct("X", {}, "Y", {}, "Z", {}, "Color", {}, "Shine", {});
if isfield(raw, "surfaces")
    S = raw.surfaces;
    if ~isstruct(S) || ~all(isfield(S, ["X" "Y" "Z"]))
        error("zmas:tree", "tree.surfaces must be a struct array with fields X, Y, Z, Color.");
    end
    for k = 1:numel(S)
        s = S(k);
        tag = sprintf("tree.surfaces(%d)", k);
        if ~isnumeric(s.X) || ~isequal(size(s.X), size(s.Y), size(s.Z)) || min(size(s.X)) < 2
            error("zmas:tree", "%s: X, Y and Z must be numeric matrices of the same size, at least 2-by-2.", tag);
        end
        if ~all(isfinite(s.X(:)) & isfinite(s.Y(:)) & isfinite(s.Z(:)))
            error("zmas:tree", "%s: X, Y and Z contain NaN or Inf.", tag);
        end
        color = [0.2 0.5 0.2];
        if isfield(s, "Color") && ~isempty(s.Color)
            color = double(s.Color);
        end
        if ~(isequal(size(color), [1 3]) || isequal(size(color), [size(s.X) 3]))
            error("zmas:tree", "%s: Color must be 1-by-3 or %d-by-%d-by-3.", tag, size(s.X, 1), size(s.X, 2));
        end
        shine = 0.1;
        if isfield(s, "Shine") && ~isempty(s.Shine)
            shine = min(1, max(0, double(s.Shine(1))));
        end
        tree.surfaces(end+1) = struct("X", double(s.X), "Y", double(s.Y), "Z", double(s.Z), ...
            "Color", min(1, max(0, color)), "Shine", shine);
    end
end

tree.ornaments = struct("P", zeros(0, 3), "Color", zeros(0, 3), "Radius", zeros(0, 1));
if isfield(raw, "ornaments") && ~isempty(raw.ornaments)
    o = raw.ornaments;
    P = points(o, "tree.ornaments");
    n = size(P, 1);
    radius = 0.15;
    if isfield(o, "Radius") && ~isempty(o.Radius)
        radius = double(o.Radius(:));
    end
    if ~(isscalar(radius) || numel(radius) == n) || any(radius <= 0 | ~isfinite(radius))
        error("zmas:tree", "tree.ornaments.Radius must be one positive number or one per ornament.");
    end
    tree.ornaments = struct("P", P, "Color", colors(o, n, "tree.ornaments"), ...
        "Radius", radius.*ones(n, 1));
end

tree.lights = struct("P", zeros(0, 3), "Color", zeros(0, 3), "Rate", zeros(0, 1), "Phase", zeros(0, 1));
if isfield(raw, "lights") && ~isempty(raw.lights)
    l = raw.lights;
    P = points(l, "tree.lights");
    n = size(P, 1);
    k = (1:n)';
    % Each bulb twinkles at its own rate and phase (golden-ratio sequences).
    tree.lights = struct("P", P, "Color", colors(l, n, "tree.lights"), ...
        "Rate", 0.35 + 0.9*mod(0.6180339887*k, 1), "Phase", 2*pi*mod(0.7548776662*k, 1));
end

tree.tinsel = zeros(0, 3);
if isfield(raw, "tinsel") && ~isempty(raw.tinsel)
    t = double(raw.tinsel);
    if size(t, 2) ~= 3 || ~all(isfinite(t(:)))
        error("zmas:tree", "tree.tinsel must be an m-by-3 array of finite points.");
    end
    tree.tinsel = t;
end
end

function P = points(s, tag)
if ~isstruct(s) || ~isfield(s, "P")
    error("zmas:tree", "%s must be a struct with fields P and Color.", tag);
end
P = double(s.P);
if isempty(P)
    P = zeros(0, 3);
end
if size(P, 2) ~= 3 || ~all(isfinite(P(:)))
    error("zmas:tree", "%s.P must be an n-by-3 array of finite points.", tag);
end
end

function C = colors(s, n, tag)
C = repmat([1 1 1], n, 1);
if isfield(s, "Color") && ~isempty(s.Color)
    C = double(s.Color);
    if isequal(size(C), [1 3])
        C = repmat(C, n, 1);
    end
end
if ~isequal(size(C), [n 3])
    error("zmas:tree", "%s.Color must be 1-by-3 or %d-by-3.", tag, n);
end
C = min(1, max(0, C));
end

function [V, F, C] = ornamentMesh(o)
% One patch of spheres: a unit sphere scaled and moved to every center.
[bx, by, bz] = sphere(12);
ball = surf2patch(bx, by, bz);
nv = size(ball.vertices, 1);
n = size(o.P, 1);
A = ball.vertices.*reshape(o.Radius, 1, 1, n) + permute(o.P, [3 2 1]);
V = reshape(permute(A, [1 3 2]), nv*n, 3);
F = reshape(permute(ball.faces + reshape(nv*(0:n - 1), 1, 1, n), [1 3 2]), [], size(ball.faces, 2));
C = repelem(o.Color, nv, 1);
end

function msg = codeMessage(ME, workFile)
% The error as a reader of myTree.m wants it: the line, then the message.
msg = string(ME.message);
msg = regexprep(msg, "^Error:\s*", "");                % parse errors carry their own prefix
msg = regexprep(msg, "File: \S+ Line: (\d+) Column: (\d+)\s*", "Line $1, column $2: ");
if ~isempty(ME.stack)
    hit = find(strcmpi({ME.stack.file}, workFile), 1);
    if ~isempty(hit)
        msg = sprintf("Line %d: %s", ME.stack(hit).line, msg);
    end
end
msg = strtrim(msg);
end

function writeWorkFile(templateFile, workFile)
% myTree.m starts as a copy of defaultTree.m, renamed to match its file.
txt = fileread(templateFile);
txt = regexprep(txt, "function tree = defaultTree\(p\)", "function tree = myTree(p)", "once");
txt = regexprep(txt, "%DEFAULTTREE", "%MYTREE", "once");
fid = fopen(workFile, "w", "n", "UTF-8");
if fid < 0
    error("zmas:write", "Cannot write %s.", workFile);
end
fwrite(fid, txt, "char");
fclose(fid);
end

function stamp = fileStamp(file)
d = dir(file);
if isempty(d)
    stamp = NaN;
else
    stamp = d.datenum + d.bytes*1e-12;
end
end

function setCamera(a, cam)
a.CameraUpVector = [0 1 0];
a.CameraTarget = cam.tgt;
a.CameraPosition = cam.pos;
a.CameraViewAngle = cam.va;
end

function orbitCamera(a, dAz, dEl)
% Orbit the camera about its target with +y kept up; elevation stops short
% of the poles so the view never flips.
tgt = a.CameraTarget;
v = a.CameraPosition - tgt;
r = norm(v);
az = atan2d(v(1), v(3)) + dAz;
el = min(85, max(-85, asind(v(2)/r) + dEl));
a.CameraPosition = tgt + r*[cosd(el)*sind(az), sind(el), cosd(el)*cosd(az)];
a.CameraUpVector = [0 1 0];
end

function setFrameMode(a, mode)
show = @(tag, on) set(findobj(a, "Tag", tag), "Visible", on);
show("paper", mode == "paper");
show("3d", mode ~= "paper");
end

function [xs, ys] = gridLines(gx, gy)
% Polyline (NaN separated) for a grid of lines x = gx and y = gy.
nx = numel(gx);
ny = numel(gy);
xs = [repmat(gx, 2, 1); nan(1, nx)];
ys = [repmat([gy(1); gy(end)], 1, nx); nan(1, nx)];
xs = [xs(:); reshape([repmat([gx(1); gx(end)], 1, ny); nan(1, ny)], [], 1)];
ys = [ys(:); reshape([repmat(gy, 2, 1); nan(1, ny)], [], 1)];
end

function arrowhead(a, tip, direction, tag)
len = 0.75;
rad = 0.24;
[x, y, z] = cylinder([rad 0], 18);
% cylinder runs along +z from 0 to 1; scale, then rotate +z onto direction.
P = [x(:) y(:) z(:)*len - len]';
zAxis = [0 0 1];
k = cross(zAxis, direction);
if norm(k) < 1e-9
    Rm = diag([1 1 sign(dot(zAxis, direction))]);
else
    Rm = axisAngle(k/norm(k), acos(dot(zAxis, direction)));
end
P = Rm*P + tip(:);
surface(a, reshape(P(1, :), size(x)), reshape(P(2, :), size(x)), reshape(P(3, :), size(x)), ...
    "FaceColor", [0.07 0.07 0.07], "EdgeColor", "none", "FaceLighting", "none", "Tag", tag);
end

function R = axisAngle(k, a)
% Rotation by angle a (radians) about the unit vector k (Rodrigues).
K = [0 -k(3) k(2); k(3) 0 -k(1); -k(2) k(1) 0];
R = eye(3) + sin(a)*K + (1 - cos(a))*(K*K);
end

function R = axisPose(key)
% The fixed pose for a named axis: the trunk (local +y) along that axis, the
% star facing the graph-paper camera wherever it can.
switch key
    case "+y", R = eye(3);
    case "-y", R = axisAngle([0 0 1], pi);
    case "+x", R = axisAngle([0 0 1], -pi/2);
    case "-x", R = axisAngle([0 0 1], pi/2);
    case "+z", R = axisAngle([1 0 0], pi/2);
    case "-z", R = axisAngle([1 0 0], -pi/2);
end
R = round(R);                                % exact zeros and ones
end

function [k, a] = rotationOf(M)
% Axis k (unit row vector) and angle a in [0, pi] of the rotation matrix M.
a = acos(max(-1, min(1, (trace(M) - 1)/2)));
if a < 1e-9
    k = [0 1 0];
elseif pi - a < 1e-6
    B = (M + eye(3))/2;                      % k*k' for a half turn
    [~, i] = max(diag(B));
    k = (B(:, i)/sqrt(B(i, i)))';
else
    k = [M(3, 2) - M(2, 3), M(1, 3) - M(3, 1), M(2, 1) - M(1, 2)]/(2*sin(a));
end
k = k/norm(k);
end

function R = rotY(a)
R = [cos(a) 0 sin(a); 0 1 0; -sin(a) 0 cos(a)];
end

function R = orthonormal(R)
[U, ~, V] = svd(R);
R = U*V';
end

function key = axisKey(d)
% "+x", "-y", ... when d lies along a coordinate axis, "" otherwise.
key = "";
[big, i] = max(abs(d));
if big > 1 - 5e-5
    letters = 'xyz';
    if d(i) < 0
        key = "-" + letters(i);
    else
        key = "+" + letters(i);
    end
end
end

function v = number(data, name, lo, hi)
v = field(data, name);
if ~isnumeric(v) || ~isscalar(v) || ~isfinite(v)
    error("zmas:badValue", "%s must be a number.", name);
end
v = min(hi, max(lo, double(v)));
end

function v = field(data, name)
if ~isstruct(data) || ~isfield(data, name)
    error("zmas:missingField", "Missing %s.", name);
end
v = data.(name);
end

function tf = flag(v)
if ~(islogical(v) || isnumeric(v)) || ~isscalar(v)
    error("zmas:badFlag", "Expected true or false.");
end
tf = logical(v);
end
