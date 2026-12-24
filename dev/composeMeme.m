function composeMeme(captions, shots, outFile)
%COMPOSEMEME Stack screenshots beside bold captions, in the meme's layout.
%   composeMeme(captions, shots, outFile) writes one PNG: row i has
%   captions(i) on the left and the image shots{i} on the right at its own
%   pixel size (no scaling, so window text stays sharp), with black rules
%   between rows. shots may also be a list of PNG file names.
%
%       f = "shot-" + (1:3) + ".png";
%       composeMeme(["Xmas Tree" "Ymas Tree" "Zmas Tree"], f, "meme.png")

arguments
    captions (1,:) string
    shots
    outFile (1,1) string
end
if isstring(shots) || iscellstr(shots)
    shots = cellfun(@imread, cellstr(shots), "UniformOutput", false);
end
n = numel(captions);
assert(numel(shots) == n, "composeMeme:count", "One screenshot per caption.");

margin = 44;          % around each screenshot
captionW = 560;       % caption column
rule = 3;             % black line between rows
shotW = max(cellfun(@(s) size(s, 2), shots));
rowH = max(cellfun(@(s) size(s, 1), shots)) + 2*margin;
W = captionW + shotW + 2*margin;
canvas = 255*ones(n*rowH + (n - 1)*rule, W, 3, "uint8");

for i = 1:n
    top = (i - 1)*(rowH + rule);
    % Caption, rendered on its own and pasted, vertically centered.
    cap = renderCaption(captions(i), captionW, rowH);
    canvas(top + (1:rowH), 1:captionW, :) = cap;
    % Screenshot at 1:1, inside a 1-pixel gray frame.
    s = shots{i};
    if size(s, 3) == 1
        s = repmat(s, 1, 1, 3);
    end
    [h, w, ~] = size(s);
    r0 = top + margin + floor((rowH - 2*margin - h)/2);
    c0 = captionW + margin;
    canvas(r0 + (0:h + 1), c0 + (0:w + 1), :) = 140;
    canvas(r0 + (1:h), c0 + (1:w), :) = s(:, :, 1:3);
    if i < n
        canvas(top + rowH + (1:rule), :, :) = 0;
    end
end
imwrite(canvas, outFile);
end

function im = renderCaption(text_, w, h)
% Bold black caption on white, left aligned with a margin, w-by-h pixels.
f = figure("Visible", "off", "Color", "w", "Units", "pixels", "Position", [0 0 w h], ...
    "MenuBar", "none", "ToolBar", "none");
cleanup = onCleanup(@() delete(f));
ax = axes(f, "Units", "normalized", "Position", [0 0 1 1], "Visible", "off", ...
    "XLim", [0 1], "YLim", [0 1]);
text(ax, 80/w, 0.5, text_, "FontUnits", "pixels", "FontSize", 66, "FontWeight", "bold", ...
    "FontName", "Segoe UI", "Color", [0.05 0.05 0.05], "VerticalAlignment", "middle", ...
    "Interpreter", "none");
im = print(f, "-RGBImage", "-r0");
im = fitToSize(im, h, w);
end

function out = fitToSize(im, h, w)
% print can be off by a pixel or two; crop or pad to exactly h-by-w.
out = 255*ones(h, w, 3, "uint8");
hh = min(h, size(im, 1));
ww = min(w, size(im, 2));
out(1:hh, 1:ww, :) = im(1:hh, 1:ww, :);
end
