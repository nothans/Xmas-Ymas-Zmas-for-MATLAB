function memeScreens(outFile, shotDir)
%MEMESCREENS The Xmas, Ymas, Zmas meme built from real screens of the app.
%   memeScreens(outFile, shotDir) opens the app, sets it to each of the
%   three states, and stacks the three window screenshots next to their
%   captions in the meme layout. Needs a display (a desktop session or
%   matlab -nodesktop, not -batch).
%
%   The screenshots are real window pixels taken by grabWindow.ps1, which
%   runs alongside: for each state this function writes ready-<i>.txt to
%   shotDir and waits for shot-<i>.png. (exportapp redraws the HTML panel
%   from its markup and loses the slider and button styling, so it is not
%   used.) Start the grabber first:
%       pwsh dev/grabWindow.ps1 -Folder <shotDir>

arguments
    outFile (1,1) string = fullfile(tempdir, "xmas-ymas-zmas-screens.png")
    shotDir (1,1) string = fullfile(tempdir, "zmas-shots")
end
here = fileparts(mfilename("fullpath"));
addpath(fileparts(here));
if ~isfolder(shotDir)
    mkdir(shotDir);
end
delete(fullfile(shotDir, "*.png"));
delete(fullfile(shotDir, "ready-*.txt"));

app = zmasTree();
fig = app.Figure;
cleanup = onCleanup(@() delete(fig));
fig.Position = [40 40 1600 820];
waitForPanel(fig);

steps = {"Xmas Tree", "+x", "paper"; "Ymas Tree", "+y", "paper"; "Zmas Tree", "+z", "3d"};
shots = cell(1, 3);
for i = 1:3
    app.dispatch("SetView", steps{i, 3});
    app.dispatch("SnapAxis", steps{i, 2});
    pause(1.6);              % tween, then let the panel and axes repaint
    drawnow;
    writelines("ready", fullfile(shotDir, sprintf("ready-%d.txt", i)));
    file = fullfile(shotDir, sprintf("shot-%d.png", i));
    t0 = tic;
    while ~isfile(file)
        if toc(t0) > 30
            error("memeScreens:noShot", "No screenshot from grabWindow.ps1 for step %d.", i);
        end
        pause(0.1);           % keeps the twinkle timer and the window painting
    end
    pause(0.2);
    shots{i} = imread(file);
end
delete(cleanup);

composeMeme(string(steps(:, 1)), shots, outFile);
fprintf("wrote %s\n", outFile);
end

function waitForPanel(fig)
% The panel's first State reply sets the heading; give the HTML time to load.
t0 = tic;
while toc(t0) < 6
    pause(0.25);
    drawnow;
end
if ~isvalid(fig)
    error("memeScreens:closed", "The app closed before the capture.");
end
end
