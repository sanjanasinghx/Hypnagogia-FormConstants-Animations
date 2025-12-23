%% Hypnagogia_FormConstants_DualPanel_Publication.m
% 60 s dual-panel animation:
%   left:  honeycomb lattice (white on black), comes out of noise after ~12 s
%   right: spiral/tunnel (black on red), comes out of noise after ~12 s, then
%          zooms and rotates (the "ascend/descend" feeling)
% Saves a GIF and an MP4 (written straight from RGB frames, no getframe)

clear; close all; clc;

%% Settings
durSec   = 60;     % total duration (seconds)
fps      = 20;     % MP4 frames/sec
gifFps   = 12;     % GIF frames/sec (lower = smaller file)
N        = 560;    % per-panel resolution (NxN)

tOn      = 12;     % seconds: patterns start emerging
tFull    = 22;     % seconds: patterns become strong/solid

outBase  = "Hypnagogia_FormConstants_DualPanel_Publication";
mp4Path  = fullfile(pwd, outBase + ".mp4");
gifPath  = fullfile(pwd, outBase + ".gif");

% canvas layout (white background around the panels)
padTop   = 120;    % space for title/subtitles
padSide  = 70;
gap      = 60;
padBot   = 60;

%% Sizes
% video encoders want even sizes
if mod(N,2) ~= 0, N = N + 1; end

H = padTop + N + padBot;
W = padSide + N + gap + N + padSide;
if mod(H,2) ~= 0, H = H + 1; end
if mod(W,2) ~= 0, W = W + 1; end

% panel positions
xL1 = padSide + 1;
xL2 = xL1 + N - 1;
xR1 = padSide + N + gap + 1;
xR2 = xR1 + N - 1;
y1  = padTop + 1;
y2  = y1 + N - 1;

%% Coordinate grid
% [-1,1] coordinates so zoom and rotation are easy
[x, y] = meshgrid(linspace(-1,1,N), linspace(-1,1,N));
r  = sqrt(x.^2 + y.^2) + 1e-6;
th = atan2(y, x);

%% Video + GIF writers
gifStride = max(1, round(fps / gifFps));   % write every k-th frame to GIF

useAVI = false;
try
    v = VideoWriter(mp4Path, "MPEG-4");
    v.FrameRate = fps;
    open(v);
catch
    % fall back to AVI if MPEG-4 isn't available
    useAVI = true;
    mp4Path = fullfile(pwd, outBase + ".avi");
    v = VideoWriter(mp4Path, "Motion JPEG AVI");
    v.FrameRate = fps;
    open(v);
end

%% Preview figure
% just for watching while it runs, export uses the computed frames
doPreview = true;

if doPreview
    fig = figure("Color","w","Name","Hypnagogia dual panel");
    ax = axes(fig);
    axis(ax,"off");
    hIm = imshow(uint8(255*ones(H,W,3)), "Parent", ax); %#ok<NASGU>
    drawnow;
end

%% Main loop
nFrames = durSec * fps;
gifInitialized = false;
gifDelay = 1/gifFps;

for k = 1:nFrames
    t = (k-1)/fps;

    % a(t): 0 before tOn, ramps to 1 by tFull
    a = smoothstep(tOn, tFull, t);

    % noise is strong early and drops after onset
    noiseAmp0 = 0.55;
    noiseAmp1 = 0.18;
    noiseAmp  = lerp(noiseAmp0, noiseAmp1, a);

    % left panel: honeycomb lattice
    % slight drift and rotation so it moves a bit
    rotL = 0.20*sin(2*pi*(t/16));
    driftX = 0.05*sin(2*pi*(t/18));
    driftY = 0.05*cos(2*pi*(t/21));

    Xl = (x+driftX)*cos(rotL) - (y+driftY)*sin(rotL);
    Yl = (x+driftX)*sin(rotL) + (y+driftY)*cos(rotL);

    % hex lattice edges from 3 interfering plane waves
    honeyEdges = honeycombEdges_from3Waves(Xl, Yl);

    % noise early, edges later
    nL = rand(N,N);
    leftIntensity = (1-a)*nL + a*double(honeyEdges);

    % sharpen into white lines on black
    leftIntensity = clamp01((leftIntensity - 0.35)*2.4);

    leftRGB = uint8(255 * repmat(leftIntensity, 1,1,3));

    % right panel: spiral/tunnel
    % red noise early, then the spiral appears after tOn and zooms in
    zoomBase   = 1.0 + 0.0*(t < tOn) + 0.9*a;                 % grows after onset
    zoomBreath = 1.0 + 0.18*sin(2*pi*(t/7));                  % slow breathing
    zoom       = zoomBase * zoomBreath;

    rotR = 0.35*t;  % steady rotation

    thR = th + rotR;

    % log-polar phase gives the spiral arms (looks like a tunnel when zooming)
    mArms = 8;           % number of arms
    kLog  = 10.5;        % radial frequency in log(r)
    phase = mArms*thR + kLog*log(r*zoom);

    band = 0.22;  % arm thickness
    spiralMask = abs(sin(phase)) < band;

    % grain in the red channel, fades as the spiral appears
    redBase = 0.62; % background red level
    grain = noiseAmp * (rand(N,N) - 0.5);

    rightR = clamp01(redBase + grain);

    % spiral fades in with a(t)
    spiralVis = clamp01(0.15 + 1.20*a);
    rightR(spiralMask) = (1-spiralVis)*rightR(spiralMask) + spiralVis*0.03; % near-black

    rightRGB = zeros(N,N,3,"uint8");
    rightRGB(:,:,1) = uint8(255*rightR);
    rightRGB(:,:,2) = 0;
    rightRGB(:,:,3) = 0;

    % put both panels on a white canvas
    canvas = uint8(255 * ones(H,W,3));

    canvas(y1:y2, xL1:xL2, :) = leftRGB;
    canvas(y1:y2, xR1:xR2, :) = rightRGB;

    % titles
    mainTitle = "Hypnagogic Form Constants: from Noise to Geometry";
    leftTitle = "Honeycomb Lattices (Kluver's form constant)";
    rightTitle= "Spiral/Tunnel Patterns (Kluver's form constant)";

    canvas = drawLabel(canvas, mainTitle, [round(W*0.12), 20], [0 0 0], [255 255 255]);
    canvas = drawLabel(canvas, leftTitle,  [xL1+10, 65],   [0 0 0], [255 255 255]);
    canvas = drawLabel(canvas, rightTitle, [xR1+10, 65],   [0 0 0], [255 255 255]);

    % time stamp, bottom left of each panel
    tStr = sprintf("t = %.1fs", t);
    canvas = drawLabel(canvas, tStr, [xL1+12, y2-34], [255 255 255], [0 0 0]);
    canvas = drawLabel(canvas, tStr, [xR1+12, y2-34], [255 255 255], [0 0 0]);

    % write frame
    writeVideo(v, im2frame(canvas));

    % GIF gets every gifStride-th frame
    if mod(k-1, gifStride) == 0
        if ~gifInitialized
            [A, map] = rgb2ind(canvas, 256);
            imwrite(A, map, gifPath, "gif", "LoopCount", inf, "DelayTime", gifDelay);
            gifInitialized = true;
        else
            [A, map] = rgb2ind(canvas, 256);
            imwrite(A, map, gifPath, "gif", "WriteMode", "append", "DelayTime", gifDelay);
        end
    end

    if doPreview && isvalid(fig)
        imshow(canvas, "Parent", ax);
        drawnow limitrate;
    end
end

close(v);

fprintf("\nDone.\n");
fprintf("Saved video to: %s\n", mp4Path);
fprintf("Saved GIF   to: %s\n\n", gifPath);

%% Helper functions

function y = clamp01(x)
y = min(1, max(0, x));
end

function v = lerp(a,b,t)
v = a + (b-a).*t;
end

function s = smoothstep(edge0, edge1, x)
% smooth 0 to 1 ramp
if x <= edge0, s = 0; return; end
if x >= edge1, s = 1; return; end
u = (x-edge0) / (edge1-edge0);
s = u*u*(3 - 2*u);
end

function edges = honeycombEdges_from3Waves(X, Y)
% three plane waves 60 deg apart give a hex lattice
k = 9.5; % controls cell size
w1 = cos(k*( 1.0*X + 0.0*Y));
w2 = cos(k*(-0.5*X + (sqrt(3)/2)*Y));
w3 = cos(k*(-0.5*X - (sqrt(3)/2)*Y));

f = w1 + w2 + w3;

% keep only the ridges as thin edges
g = abs(sin(3.0*f));
edges = g > 0.92;

% remove small specks (needs Image Processing Toolbox, skipped if missing)
try
    edges = bwareaopen(edges, 25);
catch
end
end

function img = drawLabel(img, txt, xy, textColor, boxColor)
% draw text into the image with insertText, or a small box if it is missing
try
    img = insertText(img, xy, txt, ...
        "FontSize", 18, ...
        "BoxOpacity", 0.0, ...
        "TextColor", textColor, ...
        "BoxColor", boxColor);
catch
    % no Computer Vision Toolbox: draw a faint box instead
    x0 = xy(1); y0 = xy(2);
    h = 18; w = 220;
    y1 = max(1,y0); y2 = min(size(img,1), y0+h);
    x1 = max(1,x0); x2 = min(size(img,2), x0+w);
    img(y1:y2, x1:x2, :) = uint8(0.92*double(img(y1:y2, x1:x2, :)) + 0.08*reshape(boxColor,1,1,3));
end
end