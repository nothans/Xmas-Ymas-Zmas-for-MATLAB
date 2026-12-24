function demoGif(outFile, shotDir, options)
%DEMOGIF Looping GIF of the app: Xmas, swing to Ymas, then Zmas, back to Xmas.
%   demoGif(outFile, shotDir) opens the app and steps its animation clock
%   frame by frame, so the motion is the app's own tween and camera glide
%   at an even frame rate however long each capture takes. Every frame is a
%   real window capture from grabWindow.ps1 (see memeScreens), which must
%   be started first with -Count equal to the frame count this prints:
%       pwsh dev/grabWindow.ps1 -Folder <shotDir> -Count <n>
%   The last segment returns to Xmas, so the loop has no jump.
%
%   Options:
%     FPS         frames per second (15)
%     Width       GIF width in pixels (960)
%     Hold        seconds on each pose; [] keeps the GIF's timeline ([])
%     Move        seconds per move between poses, used with Hold (1)
%     FigureSize  app window size in pixels ([1600 820])
%     CodePane    show the code pane (true)
%     Gif         write the GIF; false keeps only the frames in shotDir (true)
%
%   For the LinkedIn video (dev/linkedinVideo.ps1):
%       demoGif("", shotDir, FPS=30, Hold=2.2, FigureSize=[1296 1000], ...
%           CodePane=false, Gif=false)

arguments
    outFile (1,1) string = fullfile(tempdir, "zmas-tree.gif")
    shotDir (1,1) string = fullfile(tempdir, "zmas-gif-shots")
    options.FPS (1,1) double {mustBePositive} = 15
    options.Width (1,1) double {mustBePositive} = 960
    options.Hold double {mustBeScalarOrEmpty, mustBePositive} = []
    options.Move (1,1) double {mustBeGreaterThanOrEqual(options.Move, 0.9)} = 1
    options.FigureSize (1,2) double {mustBePositive} = [1600 820]
    options.CodePane (1,1) logical = true
    options.Gif (1,1) logical = true
end
here = fileparts(mfilename("fullpath"));
addpath(fileparts(here));
if ~isfolder(shotDir)
    mkdir(shotDir);
end
delete(fullfile(shotDir, "*.png"));
delete(fullfile(shotDir, "ready-*.txt"));

% Timeline in seconds: when each panel event fires, and the total length.
if isempty(options.Hold)
    events = {1.2, "SnapAxis", "+y"; ...
              3.3, "SetView", "3d"; 3.3, "SnapAxis", "+z"; ...
              5.7, "SetView", "paper"; 5.7, "SnapAxis", "+x"};
    total = 7.6;
else
    % Hold on Xmas, move, hold on Ymas, move, hold on Zmas, move back.
    H = options.Hold;
    M = options.Move;
    events = {H, "SnapAxis", "+y"; ...
              2*H + M, "SetView", "3d"; 2*H + M, "SnapAxis", "+z"; ...
              3*H + 2*M, "SetView", "paper"; 3*H + 2*M, "SnapAxis", "+x"};
    total = 3*(H + M);
end
dt = 1/options.FPS;
times = (0:round(total*options.FPS) - 1)*dt;
fprintf("frames: %d\n", numel(times));

app = zmasTree();
fig = app.Figure;
cleanup = onCleanup(@() delete(fig));
fig.Position = [40 48 options.FigureSize];
if ~options.CodePane
    layout = findobj(fig, "Type", "uigridlayout", "-depth", 1);
    layout.ColumnWidth{3} = 0;
end
pause(6);                                 % let the panel load and answer
app.dispatch("SetMotion", struct("twinkle", true, "spin", false));

% Start settled on Xmas, then run the timeline on the app's frozen clock.
base = 100;
app.setClock(base - 5);
app.dispatch("SetView", "paper");
app.dispatch("SnapAxis", "+x");
app.setClock(base - 1);
app.tick();
next = 1;
frames = cell(1, numel(times));
for k = 1:numel(times)
    t = times(k);
    app.setClock(base + t);
    while next <= size(events, 1) && events{next, 1} <= t + 1e-9
        app.dispatch(events{next, 2}, events{next, 3});
        next = next + 1;
    end
    app.tick();
    drawnow;
    pause(0.04);
    writelines("ready", fullfile(shotDir, sprintf("ready-%d.txt", k)));
    file = fullfile(shotDir, sprintf("shot-%d.png", k));
    t0 = tic;
    while ~isfile(file)
        if toc(t0) > 30
            error("demoGif:noShot", "No capture for frame %d.", k);
        end
        pause(0.02);
    end
    pause(0.05);
    if options.Gif
        frames{k} = imread(file);
    end
end
delete(cleanup);

if ~options.Gif
    fprintf("wrote %d frames to %s\n", numel(times), shotDir);
    return
end

% Write the GIF: one shared palette keeps colors steady from frame to frame.
first = shrink(frames{1}, options.Width);
[~, map] = rgb2ind(cat(1, first, shrink(frames{round(end/2)}, options.Width), ...
    shrink(frames{round(0.8*end)}, options.Width)), 255, "nodither");
for k = 1:numel(frames)
    idx = rgb2ind(shrink(frames{k}, options.Width), map, "nodither");
    if k == 1
        imwrite(idx, map, outFile, "gif", "LoopCount", Inf, "DelayTime", dt);
    else
        imwrite(idx, map, outFile, "gif", "WriteMode", "append", "DelayTime", dt);
    end
end
info = dir(outFile);
fprintf("wrote %s (%d frames, %.1f MB)\n", outFile, numel(frames), info.bytes/2^20);
end

function im = shrink(im, width)
% Area-average downscale to the target width (no toolbox needed).
[h, w, ~] = size(im);
f = w/width;
if f <= 1
    return
end
im = im2double(im);
newH = round(h/f);
rows = min(h, floor(((1:newH) - 0.5)*f) + 1);
% Box filter by averaging blocks, then sample.
k = max(1, round(f));
kernel = ones(k)/k^2;
for c = 1:3
    im(:, :, c) = conv2(im(:, :, c), kernel, "same");
end
cols = min(w, floor(((1:width) - 0.5)*f) + 1);
im = im2uint8(im(rows, cols, :));
end
