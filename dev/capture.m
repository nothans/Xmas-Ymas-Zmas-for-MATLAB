function capture(outDir)
%CAPTURE Render the app's axes for each orientation and both exports, headless.
%   capture(outDir) writes PNGs to outDir. Run hidden with matlab -batch.

arguments
    outDir (1,1) string = fullfile(tempdir, "zmas-capture")
end
here = fileparts(mfilename("fullpath"));
addpath(fileparts(here));
if ~isfolder(outDir)
    mkdir(outDir);
end

app = zmasTree(Visible="off");
cleanup = onCleanup(@() delete(app.Figure));
app.Figure.Position = [0 0 1600 820];

shots = {"+y", "paper"; "+x", "paper"; "+z", "3d"; "+z", "paper"; "-y", "3d"; "+y", "3d"};
for i = 1:size(shots, 1)
    app.dispatch("SetView", shots{i, 2});
    app.dispatch("SnapAxis", shots{i, 1});
    settle(app);
    name = sprintf("axes_%02d_%s_%s.png", i, erase(shots{i, 1}, "+"), shots{i, 2});
    exportgraphics(app.Axes, fullfile(outDir, name), "Resolution", 110);
end

app.dispatch("SetView", "paper");
app.dispatch("SetDirection", struct("az", 30, "el", 40));
settle(app);
s = app.state();
fprintf("free direction name: %s\n", s.name);
exportgraphics(app.Axes, fullfile(outDir, "axes_07_free.png"), "Resolution", 110);

tic
app.exportMeme(fullfile(outDir, "meme.png"));
fprintf("meme export: %.2f s\n", toc);
app.exportView(fullfile(outDir, "view.png"));

% The whole app, panel included, once the HTML has loaded.
app.dispatch("SnapAxis", "+z");
app.dispatch("SetView", "3d");
settle(app);
pause(3);
drawnow;
try
    exportapp(app.Figure, fullfile(outDir, "app.png"));
catch ME
    fprintf("exportapp: %s\n", ME.message);
end
fprintf("wrote %s\n", outDir);
end

function settle(app)
% Run the tween to completion without the timer.
for k = 1:80
    app.tick();
    pause(0.02);
end
end
