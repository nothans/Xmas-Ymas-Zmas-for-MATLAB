# Xmas, Ymas, Zmas for MATLAB

[![Open in MATLAB Online](https://www.mathworks.com/images/responsive/global/open-in-matlab-online.svg)](https://matlab.mathworks.com/open/github/v1?repo=nothans/Xmas-Ymas-Zmas-for-MATLAB)

A MATLAB app that points a Christmas tree along any axis, after the meme: the Xmas Tree points along x, the Ymas Tree along y, and the Zmas Tree along z.
The tree is a MATLAB function made of equations, and you can edit it while the app runs.

![The tree swings from x to y to z and back](media/zmas-tree.gif)

The same loop as video: [media/zmas-tree-loop.mp4](media/zmas-tree-loop.mp4).

## Requirements

- MATLAB R2025b or later.
- No additional toolboxes.

## Run

From the repository folder:

```matlab
zmasTree
```

To run it without installing anything, press **Open in MATLAB Online** above, then run `zmasTree` in the Command Window.

The window has three parts.

- **Panel (left).** Snap the tree to Xmas, Ymas, Zmas or their negatives, or point it by azimuth and elevation. The Tree sliders set the parameters of the tree function. Effects turns tinsel, twinkling lights, and spin on and off. View switches between graph paper and a 3-D cube, and exports a PNG of the current view or the Xmas, Ymas, Zmas triptych.
- **Plot (middle).** Drag to orbit the camera with y kept up. Scroll to zoom.
- **Code (right).** The tree function, `myTree.m`. Edit it and press Run, or press Open in Editor and save from the MATLAB Editor. The tree redraws either way. Revert restores the original.

The panel heading names the direction: `[1 1 0]` gives "(0.71x + 0.71y)mas Tree".

![Xmas, Ymas, Zmas from screens of the app](media/xmas-ymas-zmas.png)

## The tree is equations

`defaultTree.m` holds the original tree.
On first run the app copies it to `myTree.m` (ignored by git), so your edits never change the original.
The function builds the tree standing up the +y axis, and the app turns the whole tree with one transform.

| Part | Math |
|---|---|
| Foliage | One surface. A cone `E(h) = 1 - h` times a sawtooth `s(h) = mod(N*h, 1)` that makes N tiers, with branch tips `1 + 0.07*(1-s)^2*cos(11*theta)` and a droop at each rim. |
| Ornaments | A golden-angle spiral, `theta_n = n*pi*(3 - sqrt(5))`, spaced to cover the cone evenly. |
| Lights | A conical helix of 7 turns that follows the tiers. Each bulb twinkles at its own rate. |
| Tinsel | A second helix of 4.5 turns, half a turn out of phase. |
| Star | A five-point star polygon raised into a faceted solid. |

The function receives `p.Height`, `p.Tiers`, `p.Ornaments`, and `p.Lights` from the sliders.
It returns a struct with any of these fields:

| Field | Contents |
|---|---|
| `tree.surfaces` | struct array with `X`, `Y`, `Z` (same size), `Color` (1-by-3 or M-by-N-by-3), and optional `Shine` (0 to 1) |
| `tree.ornaments` | `P` (n-by-3 centers), `Color`, `Radius` |
| `tree.lights` | `P` (n-by-3), `Color` |
| `tree.tinsel` | m-by-3 points along a curve |

The app checks what the function returns.
When the code has an error, the code pane names the line in `myTree.m`, and the last tree that worked stays on screen.

## Files

| File | Contents |
|---|---|
| `zmasTree.m` | The app: figure, rendering, orientation and camera animation, code pane, file watch, and exports. |
| `zmasTree.html` | The control panel, loaded in a `uihtml` component. |
| `defaultTree.m` | The original tree function. |
| `directionName.m` | Names a direction, for example "Xmas Tree" or "(0.33x − 0.67y + 0.67z)mas Tree". |
| `dev/verify.m` | 82 headless checks: names, the tree math, axis snaps and poses, bad input, code pane errors, file watch, camera glide, timers, and exports. |
| `dev/capture.m` | Headless renders of each orientation and both exports. |
| `dev/memeScreens.m`, `dev/composeMeme.m` | The triptych image above, from window captures of the running app. |
| `dev/demoGif.m` | The looping GIF and the video frames, stepped frame by frame on the app's own animation clock. |
| `dev/linkedinVideo.ps1` | The 1920x1080 video for social posts: caption column, app, and the cycle repeated three times. |
| `dev/grabWindow.ps1` | Captures the app window with the Windows `PrintWindow` API for the scripts above. |

## Verify

```matlab
addpath("dev")
verify
```

`verify` backs up `myTree.m` and restores it at the end.
It passes 82 of 82 checks on R2026b and R2025b.

## Make the triptych, the GIF, and the video

These scripts open the app window and capture it, so they need a desktop session on Windows.
Start the window grabber first, then the MATLAB script:

```powershell
pwsh dev/grabWindow.ps1 -Folder <shots>               # 3 captures for the triptych
pwsh dev/grabWindow.ps1 -Folder <shots> -Count 114    # 114 frames for the GIF at 15 fps
```

```matlab
memeScreens("xmas-ymas-zmas.png", "<shots>")
demoGif("zmas-tree.gif", "<shots>")
```

The 1920x1080 video, [media/zmas-tree-social.mp4](media/zmas-tree-social.mp4), holds each pose for 2.2 s at 30 fps and repeats the cycle three times, so it loops in players that do not loop:

```powershell
pwsh dev/grabWindow.ps1 -Folder <frames> -Count 288 -TimeoutSeconds 900
```

```matlab
demoGif("", "<frames>", FPS=30, Hold=2.2, FigureSize=[1296 1000], CodePane=false, Gif=false)
```

```powershell
pwsh dev/linkedinVideo.ps1 -Frames <frames> -Out zmas-tree-social.mp4
```

The scripts do not use `exportapp`, which redraws the HTML panel from its markup and loses the slider and pressed-button styles.

## Fixed poses for the named axes

Free steering turns the tree the shortest way to the new direction.
The named axes do not: three shortest turns, x to y to z and back to x, leave the tree rolled 90 degrees about its own trunk, because the three turns do not compose to the identity.
So each named axis has one fixed pose, and the Xmas Tree looks the same however the tree got there.
That is also what lets the GIF and the video loop without a jump.

## Notes for uihtml apps

- A MATLAB `string` inside a struct sent with `sendEventToHTMLSource` reaches JavaScript as a one-element array, not as a string, so comparisons with `===` fail. The app sends `char`, and the panel accepts either form.
- The built-in rotate interaction assumes z up. The app turns it off and orbits the camera itself with y up.
- `delete(fig)` skips `CloseRequestFcn`. The app deletes its timers in `DeleteFcn`, which runs on both close and delete.

## How it was made

A coding agent built this app with two skills for MATLAB apps from my [Agent Skills Playground](https://github.com/matlab/agent-skills-playground):

- [`matlab-uihtml-app-builder`](https://github.com/matlab/agent-skills-playground/tree/main/skills/matlab-uihtml-app-builder) for the MATLAB and JavaScript wiring: events in both directions, input validation, timers, cancellation, and cleanup on close.
- [`matlab-uihtml-design`](https://github.com/matlab/agent-skills-playground/tree/main/skills/matlab-uihtml-design) for the panel: contrast, focus states, reduced motion, and the design guardrails.

The playground holds agent skills for MATLAB and Simulink work, from app building to performance tuning, symbolic math, and Simulink test sequences.

## License

MIT. See [LICENSE](LICENSE).
